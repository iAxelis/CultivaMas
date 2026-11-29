import { Injectable, HttpStatus } from '@nestjs/common';
import { AccionAuditoria, TipoUnidad } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';
import { AuditService } from '../../prisma/audit.service';
import { CultivoResponseDto } from './dto/cultivo-response.dto';
import { VariedadResponseDto } from './dto/variedad-response.dto';
import { TipoSueloResponseDto } from './dto/tipo-suelo-response.dto';
import { UnidadMedidaResponseDto } from './dto/unidad-medida-response.dto';
import { TipoActividadResponseDto } from './dto/tipo-actividad-response.dto';
import { MotivoMermaResponseDto } from './dto/motivo-merma-response.dto';
import {
  CreateCategoriaGastoDto,
  CategoriaGastoResponseDto,
} from './dto/categoria-gasto.dto';
import { CodigoError } from '../../common/errors/codigos-error.enum';
import { DomainError } from '../../common/errors/domain.error';
import { EntityValidationUtil } from '../../common/utils/entity-validation.util';

const CATALOGOS_CACHE_TTL_MS = 5 * 60 * 1000;

@Injectable()
export class CatalogosService {
  private readonly cache = new Map<
    string,
    { value: unknown; expiresAt: number }
  >();
  private readonly inFlight = new Map<string, Promise<unknown>>();

  constructor(
    private readonly prisma: PrismaService,
    private readonly auditService: AuditService,
  ) {}

  private async cachedQuery<T>(
    key: string,
    loader: () => Promise<T>,
  ): Promise<T> {
    const ahora = Date.now();
    const hit = this.cache.get(key);
    if (hit && hit.expiresAt > ahora) {
      return hit.value as T;
    }

    const pending = this.inFlight.get(key);
    if (pending) {
      return pending as Promise<T>;
    }

    const promise = loader()
      .then((value) => {
        this.cache.set(key, {
          value,
          expiresAt: Date.now() + CATALOGOS_CACHE_TTL_MS,
        });
        return value;
      })
      .finally(() => {
        this.inFlight.delete(key);
      });

    this.inFlight.set(key, promise);
    return promise;
  }

  /**
   * Catálogo de Cultivos agrícolas globales del sistema.
   */
  async obtenerCultivos(activo?: boolean): Promise<CultivoResponseDto[]> {
    return this.cachedQuery(`cultivos:${String(activo)}`, () =>
      this.prisma.cultivo.findMany({
        where: {
          ...(activo !== undefined ? { activo } : {}),
        },
        orderBy: { nombre: 'asc' },
      }),
    );
  }

  /**
   * Catálogo de Variedades por cultivo o generales.
   */
  async obtenerVariedades(
    cultivoId?: number,
    activo?: boolean,
  ): Promise<VariedadResponseDto[]> {
    return this.cachedQuery(
      `variedades:${cultivoId ?? 'all'}:${String(activo)}`,
      async () => {
        if (cultivoId) {
          const cultivo = await this.prisma.cultivo.findUnique({
            where: { id: cultivoId },
          });
          EntityValidationUtil.assertExists(cultivo, 'Cultivo no encontrado');
        }

        return this.prisma.variedad.findMany({
          where: {
            ...(cultivoId ? { cultivoId } : {}),
            ...(activo !== undefined ? { activo } : {}),
          },
          orderBy: { nombre: 'asc' },
        });
      },
    );
  }

  /**
   * Catálogo de Tipos agrológicos de suelo.
   */
  async obtenerTiposSuelo(): Promise<TipoSueloResponseDto[]> {
    return this.cachedQuery('tiposSuelo', () =>
      this.prisma.tipoSuelo.findMany({
        orderBy: { nombre: 'asc' },
      }),
    );
  }

  /**
   * Catálogo de Unidades de medida (filtrables por magnitud física).
   */
  async obtenerUnidadesMedida(
    tipo?: TipoUnidad,
  ): Promise<UnidadMedidaResponseDto[]> {
    return this.cachedQuery(`unidadesMedida:${tipo ?? 'all'}`, async () => {
      const unidades = await this.prisma.unidadMedida.findMany({
        where: {
          ...(tipo ? { tipo } : {}),
        },
        orderBy: { codigo: 'asc' },
      });

      return unidades.map((u) => ({
        id: u.id,
        codigo: u.codigo,
        nombre: u.nombre,
        tipo: u.tipo,
        factorABase: u.factorABase.toString(),
      }));
    });
  }

  /**
   * Catálogo de Tipos de actividad agrícola estándar.
   */
  async obtenerTiposActividad(
    activo?: boolean,
  ): Promise<TipoActividadResponseDto[]> {
    return this.cachedQuery(`tiposActividad:${String(activo)}`, () =>
      this.prisma.tipoActividad.findMany({
        where: {
          ...(activo !== undefined ? { activo } : {}),
        },
        orderBy: { nombre: 'asc' },
      }),
    );
  }

  /**
   * Catálogo de Motivos de merma y pérdida en cosecha/poscosecha.
   */
  async obtenerMotivosMerma(
    activo?: boolean,
  ): Promise<MotivoMermaResponseDto[]> {
    return this.cachedQuery(`motivosMerma:${String(activo)}`, () =>
      this.prisma.motivoMerma.findMany({
        where: {
          ...(activo !== undefined ? { activo } : {}),
        },
        orderBy: { nombre: 'asc' },
      }),
    );
  }

  /**
   * Consulta fusionada de categorías de gasto:
   * Retorna las globales del sistema (empresaId: null) MÁS las personalizadas de la empresa (RN-047).
   * Organizadas en árbol jerárquico de máximo dos niveles (RN-048).
   */
  async obtenerCategoriasGasto(
    empresaId: number,
  ): Promise<CategoriaGastoResponseDto[]> {
    return this.cachedQuery(`categoriasGasto:${empresaId}`, async () => {
      const todas = await this.prisma.categoriaGasto.findMany({
        where: {
          activo: true,
          OR: [{ empresaId: null }, { empresaId }],
        },
        include: {
          hijas: {
            where: {
              activo: true,
              OR: [{ empresaId: null }, { empresaId }],
            },
            orderBy: { nombre: 'asc' },
          },
        },
        orderBy: { nombre: 'asc' },
      });

      // Filtramos las categorías de nivel 1 (raíces sin padre) y mapeamos sus hijas de nivel 2
      const raices = todas.filter((c) => c.categoriaPadreId === null);

      return raices.map((c) => this.mapearCategoria(c, true));
    });
  }

  /**
   * Creación de categoría personalizada para la empresa (RN-047).
   * Valida estrictamente la RN-048:
   * - No puede formar ciclos.
   * - Admite como máximo dos niveles: categoría (raíz) y subcategoría (hija de raíz).
   * - No se puede crear una subcategoría de una subcategoría.
   */
  async crearCategoriaGasto(
    empresaId: number,
    dto: CreateCategoriaGastoDto,
  ): Promise<CategoriaGastoResponseDto> {
    const nombreNormalizado = dto.nombre.trim();

    // 1. Si tiene categoría padre, validar existencia, visibilidad y límite de 2 niveles (RN-048)
    if (dto.categoriaPadreId) {
      const padre = await this.prisma.categoriaGasto.findUnique({
        where: { id: dto.categoriaPadreId },
      });

      if (
        !padre ||
        !padre.activo ||
        (padre.empresaId !== null && padre.empresaId !== empresaId)
      ) {
        throw new DomainError(
          CodigoError.RECURSO_NO_ENCONTRADO,
          'La categoría padre especificada no existe o no pertenece a su empresa',
          HttpStatus.NOT_FOUND,
        );
      }

      // RN-048: Si el padre ya tiene padre, sería un tercer nivel (prohibido)
      if (padre.categoriaPadreId !== null) {
        throw new DomainError(
          CodigoError.PETICION_INVALIDA,
          'La jerarquía de categorías admite como máximo dos niveles (categoría y subcategoría). No es posible crear subniveles adicionales (RN-048).',
          HttpStatus.BAD_REQUEST,
        );
      }
    }

    // 2. Validar que no exista una categoría activa con el mismo nombre en la empresa y mismo nivel
    const duplicada = await this.prisma.categoriaGasto.findFirst({
      where: {
        nombre: nombreNormalizado,
        activo: true,
        categoriaPadreId: dto.categoriaPadreId || null,
        OR: [{ empresaId: null }, { empresaId }],
      },
    });

    if (duplicada) {
      throw new DomainError(
        CodigoError.CONFLICTO,
        `Ya existe una categoría o subcategoría activa con el nombre '${nombreNormalizado}' en este nivel`,
        HttpStatus.CONFLICT,
      );
    }

    // 3. Crear categoría personalizada asociada al tenant y auditar en la misma transacción (RN-047, RN-043, ADR-001)
    const nuevaCategoria = await this.prisma.$transaction(async (tx) => {
      const creada = await tx.categoriaGasto.create({
        data: {
          empresaId,
          nombre: nombreNormalizado,
          descripcion: dto.descripcion?.trim() || null,
          categoriaPadreId: dto.categoriaPadreId || null,
          activo: true,
        },
      });

      await this.auditService.registrar(
        {
          empresaId,
          entidad: 'categoria_gasto',
          entidadId: creada.id,
          accion: AccionAuditoria.CREAR,
          valoresNuevos: {
            id: creada.id,
            nombre: creada.nombre,
            categoriaPadreId: creada.categoriaPadreId,
          },
        },
        tx,
      );

      return creada;
    });

    this.cache.delete(`categoriasGasto:${empresaId}`);

    return this.mapearCategoria(nuevaCategoria, false);
  }

  async eliminarCategoriaGasto(empresaId: number, id: number): Promise<void> {
    const categoria = await this.prisma.categoriaGasto.findUnique({
      where: { id },
      include: {
        hijas: {
          select: { id: true },
        },
        _count: { select: { gastos: true } },
      },
    });

    if (!categoria || !categoria.activo || categoria.empresaId !== empresaId) {
      throw new DomainError(
        CodigoError.RECURSO_NO_ENCONTRADO,
        'La categoría personalizada no existe o no pertenece a su empresa',
        HttpStatus.NOT_FOUND,
      );
    }

    if (categoria.hijas.length > 0 || categoria._count.gastos > 0) {
      throw new DomainError(
        CodigoError.CONFLICTO,
        'No se puede eliminar una categoría con subcategorías o gastos asociados',
        HttpStatus.CONFLICT,
      );
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.categoriaGasto.delete({ where: { id } });
      await this.auditService.registrar(
        {
          empresaId,
          entidad: 'categoria_gasto',
          entidadId: id,
          accion: AccionAuditoria.ELIMINAR,
          valoresAnteriores: {
            id,
            nombre: categoria.nombre,
            categoriaPadreId: categoria.categoriaPadreId,
          },
        },
        tx,
      );
    });

    this.cache.delete(`categoriasGasto:${empresaId}`);
  }

  private mapearCategoria(
    c: {
      id: number;
      empresaId: number | null;
      categoriaPadreId: number | null;
      nombre: string;
      descripcion: string | null;
      activo: boolean;
      hijas?: Array<{
        id: number;
        empresaId: number | null;
        categoriaPadreId: number | null;
        nombre: string;
        descripcion: string | null;
        activo: boolean;
      }>;
    },
    incluirHijas: boolean,
  ): CategoriaGastoResponseDto {
    return {
      id: c.id,
      empresaId: c.empresaId,
      esPersonalizada: c.empresaId !== null,
      categoriaPadreId: c.categoriaPadreId,
      nombre: c.nombre,
      descripcion: c.descripcion,
      activo: c.activo,
      ...(incluirHijas && c.hijas
        ? {
            subcategorias: c.hijas.map((h) => this.mapearCategoria(h, false)),
          }
        : {}),
    };
  }
}
