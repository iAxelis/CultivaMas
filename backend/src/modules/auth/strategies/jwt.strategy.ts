import { Injectable } from '@nestjs/common';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { ConfigService } from '@nestjs/config';
import { ClsService } from 'nestjs-cls';
import { PrismaService } from '../../../prisma/prisma.service';
import {
  JwtPayload,
  UsuarioAutenticado,
} from '../interfaces/jwt-payload.interface';
import { AppClsStore } from '../../../common/context/app-cls.store';
import { CodigoError } from '../../../common/errors/codigos-error.enum';
import { DomainError } from '../../../common/errors/domain.error';

interface RolPermisosCacheEntry {
  codigo: string;
  permisos: string[];
  expiresAt: number;
}

interface UsuarioValidacionSnapshot {
  id: number;
  empresaId: number;
  rolId: number;
  nombre: string;
  apellido: string;
  correo: string;
  activo: boolean;
  deletedAt: Date | null;
  cambioContrasenaEn: Date | null;
  empresa: {
    id: number;
    nombre: string;
    estadoSuscripcion: string;
    activo: boolean;
    deletedAt: Date | null;
  } | null;
  rol?: {
    codigo: string;
    permisos: Array<{ permiso: { codigo: string } }>;
  } | null;
  rolCodigo: string;
  permisos: string[];
}

const ROL_PERMISOS_CACHE_TTL_MS = 10 * 60 * 1000;

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  private readonly rolPermisosCache = new Map<number, RolPermisosCacheEntry>();
  private readonly inFlightUsuarios = new Map<
    number,
    Promise<UsuarioValidacionSnapshot | null>
  >();

  constructor(
    configService: ConfigService,
    private readonly prisma: PrismaService,
    private readonly cls: ClsService<AppClsStore>,
  ) {
    const secret = configService.get<string>('JWT_SECRET');
    if (!secret) {
      throw new Error('JWT_SECRET no configurado');
    }

    super({
      jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(),
      ignoreExpiration: false,
      secretOrKey: secret,
    });
  }

  /**
   * Revalidación continua de acceso en cada petición (RN-072).
   * Comprueba que el usuario y la empresa sigan activos, y obtiene los permisos vigentes del rol.
   * Optimizado con caché de permisos estáticos por rol y coalescing de lecturas concurrentes
   * del mismo usuario (sin ventana obsoleta entre peticiones secuenciales).
   */
  async validate(payload: JwtPayload): Promise<UsuarioAutenticado> {
    const usuario = await this.obtenerUsuarioValidado(payload.sub);

    if (!usuario || usuario.deletedAt !== null || !usuario.activo) {
      throw new DomainError(
        CodigoError.NO_AUTENTICADO,
        'Usuario inactivo, eliminado o no encontrado',
        401,
      );
    }

    if (
      !usuario.empresa ||
      usuario.empresa.deletedAt !== null ||
      !usuario.empresa.activo
    ) {
      throw new DomainError(
        CodigoError.NO_AUTENTICADO,
        'La empresa asociada se encuentra inactiva o eliminada',
        401,
      );
    }

    // Invalida AccessTokens emitidos antes del último cambio de contraseña (RN-076 y §3.23.1).
    // Importante: se trunca cambioContrasenaEn a segundos para evitar falsos positivos por milisegundos.
    if (usuario.cambioContrasenaEn && payload.iat) {
      const cambioContrasenaSec = Math.floor(
        usuario.cambioContrasenaEn.getTime() / 1000,
      );
      if (payload.iat < cambioContrasenaSec) {
        throw new DomainError(
          CodigoError.NO_AUTENTICADO,
          'Sesión invalidada por cambio de contraseña. Inicie sesión nuevamente.',
          401,
        );
      }
    }

    // Propagar al contexto por petición (CLS) para auditoría y multi-tenancy
    this.cls.set('usuarioId', usuario.id);
    this.cls.set('empresaId', usuario.empresaId);
    this.cls.set('rolCodigo', usuario.rolCodigo);
    this.cls.set('permisos', usuario.permisos);

    return {
      id: usuario.id,
      empresaId: usuario.empresaId,
      nombre: usuario.nombre,
      apellido: usuario.apellido,
      correo: usuario.correo,
      rol: usuario.rolCodigo,
      permisos: usuario.permisos,
      estadoSuscripcion: usuario.empresa.estadoSuscripcion,
    };
  }

  private async obtenerUsuarioValidado(
    userId: number,
  ): Promise<UsuarioValidacionSnapshot | null> {
    const pendiente = this.inFlightUsuarios.get(userId);
    if (pendiente) {
      return pendiente;
    }

    const promesa = this.cargarUsuarioDesdeDb(userId).finally(() => {
      this.inFlightUsuarios.delete(userId);
    });
    this.inFlightUsuarios.set(userId, promesa);
    return promesa;
  }

  private async cargarUsuarioDesdeDb(
    userId: number,
  ): Promise<UsuarioValidacionSnapshot | null> {
    const usuario = (await this.prisma.usuario.findUnique({
      where: { id: userId },
      select: {
        id: true,
        empresaId: true,
        rolId: true,
        nombre: true,
        apellido: true,
        correo: true,
        activo: true,
        deletedAt: true,
        cambioContrasenaEn: true,
        empresa: {
          select: {
            id: true,
            nombre: true,
            estadoSuscripcion: true,
            activo: true,
            deletedAt: true,
          },
        },
      },
    })) as Omit<UsuarioValidacionSnapshot, 'rolCodigo' | 'permisos'> | null;

    if (!usuario) {
      return null;
    }

    const { codigo, permisos } = await this.resolverRolYPermisos(
      usuario.rolId,
      usuario.rol,
    );

    return {
      ...usuario,
      rolCodigo: codigo,
      permisos,
    };
  }

  private async resolverRolYPermisos(
    rolId: number | undefined,
    rolInline?: UsuarioValidacionSnapshot['rol'],
  ): Promise<{ codigo: string; permisos: string[] }> {
    if (rolInline?.codigo && Array.isArray(rolInline.permisos)) {
      return {
        codigo: rolInline.codigo,
        permisos: rolInline.permisos.map((rp) => rp.permiso.codigo),
      };
    }

    const ahora = Date.now();
    if (typeof rolId === 'number') {
      const enCache = this.rolPermisosCache.get(rolId);
      if (enCache && enCache.expiresAt > ahora) {
        return { codigo: enCache.codigo, permisos: enCache.permisos };
      }

      const rolDb = await this.prisma.rol.findUnique({
        where: { id: rolId },
        select: {
          codigo: true,
          permisos: {
            select: {
              permiso: {
                select: { codigo: true },
              },
            },
          },
        },
      });

      if (rolDb) {
        const resuelto = {
          codigo: rolDb.codigo,
          permisos: rolDb.permisos.map((rp) => rp.permiso.codigo),
        };
        this.rolPermisosCache.set(rolId, {
          ...resuelto,
          expiresAt: ahora + ROL_PERMISOS_CACHE_TTL_MS,
        });
        return resuelto;
      }
    }

    return { codigo: '', permisos: [] };
  }
}
