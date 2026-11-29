import { ConfigService } from '@nestjs/config';
import { ClsService } from 'nestjs-cls';
import { JwtStrategy } from './jwt.strategy';
import { PrismaService } from '../../../prisma/prisma.service';
import { AppClsStore } from '../../../common/context/app-cls.store';
import { DomainError } from '../../../common/errors/domain.error';

describe('JwtStrategy (RN-072, RN-076)', () => {
  let strategy: JwtStrategy;

  const mockConfigService = {
    get: jest.fn((key: string) =>
      key === 'JWT_SECRET'
        ? 'super-secret-jwt-key-for-unit-tests-64-chars'
        : '',
    ),
  };

  const mockPrismaService = {
    usuario: {
      findUnique: jest.fn(),
    },
    rol: {
      findUnique: jest.fn(),
    },
  };

  const mockClsService = {
    set: jest.fn(),
  };

  const crearUsuarioBase = (
    overrides: Partial<{
      activo: boolean;
      deletedAt: Date | null;
      cambioContrasenaEn: Date | null;
      empresaActivo: boolean;
      empresaDeletedAt: Date | null;
    }> = {},
  ) => ({
    id: 1,
    empresaId: 10,
    rolId: 2,
    nombre: 'Carlos',
    apellido: 'Mendoza',
    correo: 'carlos@valleverde.mx',
    activo: overrides.activo ?? true,
    deletedAt: overrides.deletedAt ?? null,
    cambioContrasenaEn: overrides.cambioContrasenaEn ?? null,
    empresa: {
      id: 10,
      nombre: 'Agrícola Valle Verde',
      estadoSuscripcion: 'ACTIVA',
      activo: overrides.empresaActivo ?? true,
      deletedAt: overrides.empresaDeletedAt ?? null,
    },
  });

  beforeEach(() => {
    jest.clearAllMocks();
    mockPrismaService.rol.findUnique.mockResolvedValue({
      codigo: 'ADMIN',
      permisos: [
        { permiso: { codigo: 'ciclo:crear' } },
        { permiso: { codigo: 'venta:ver' } },
      ],
    });
    strategy = new JwtStrategy(
      mockConfigService as unknown as ConfigService,
      mockPrismaService as unknown as PrismaService,
      mockClsService as unknown as ClsService<AppClsStore>,
    );
  });

  it('reutiliza la caché de permisos del rol entre peticiones sin repetir joins de rol/permiso', async () => {
    mockPrismaService.usuario.findUnique.mockResolvedValue(crearUsuarioBase());

    const res1 = await strategy.validate({
      sub: 1,
      empresaId: 10,
      rol: 'ADMIN',
      iat: Math.floor(Date.now() / 1000),
    });
    const res2 = await strategy.validate({
      sub: 1,
      empresaId: 10,
      rol: 'ADMIN',
      iat: Math.floor(Date.now() / 1000),
    });

    expect(res1.permisos).toEqual(['ciclo:crear', 'venta:ver']);
    expect(res2.permisos).toEqual(['ciclo:crear', 'venta:ver']);
    expect(mockPrismaService.rol.findUnique).toHaveBeenCalledTimes(1);
    expect(mockPrismaService.usuario.findUnique).toHaveBeenCalledTimes(2);
  });

  it('coalesce lecturas concurrentes del mismo usuario y propaga CLS a cada petición', async () => {
    mockPrismaService.usuario.findUnique.mockImplementation(
      () =>
        new Promise((resolve) =>
          setTimeout(() => resolve(crearUsuarioBase()), 15),
        ),
    );

    const payload = {
      sub: 1,
      empresaId: 10,
      rol: 'ADMIN',
      iat: Math.floor(Date.now() / 1000),
    };

    const resultados = await Promise.all([
      strategy.validate(payload),
      strategy.validate(payload),
      strategy.validate(payload),
      strategy.validate(payload),
      strategy.validate(payload),
    ]);

    expect(resultados).toHaveLength(5);
    expect(mockPrismaService.usuario.findUnique).toHaveBeenCalledTimes(1);
    expect(mockPrismaService.rol.findUnique).toHaveBeenCalledTimes(1);
    expect(mockClsService.set).toHaveBeenCalledWith('empresaId', 10);
    expect(
      mockClsService.set.mock.calls.filter((c) => c[0] === 'usuarioId'),
    ).toHaveLength(5);
  });

  it('rechaza inmediatamente al usuario si es desactivado entre peticiones secuenciales (RN-072)', async () => {
    mockPrismaService.usuario.findUnique.mockResolvedValueOnce(
      crearUsuarioBase({ activo: true }),
    );
    await expect(
      strategy.validate({ sub: 1, empresaId: 10, rol: 'ADMIN' }),
    ).resolves.toMatchObject({ id: 1 });

    mockPrismaService.usuario.findUnique.mockResolvedValueOnce(
      crearUsuarioBase({ activo: false }),
    );
    await expect(
      strategy.validate({ sub: 1, empresaId: 10, rol: 'ADMIN' }),
    ).rejects.toThrow(DomainError);
  });

  it('invalida tokens emitidos antes del último cambio de contraseña (RN-076)', async () => {
    const cambio = new Date('2026-11-26T10:00:00.000Z');
    mockPrismaService.usuario.findUnique.mockResolvedValue(
      crearUsuarioBase({ cambioContrasenaEn: cambio }),
    );

    const iatAnterior = Math.floor(cambio.getTime() / 1000) - 5;
    await expect(
      strategy.validate({
        sub: 1,
        empresaId: 10,
        rol: 'ADMIN',
        iat: iatAnterior,
      }),
    ).rejects.toThrow(DomainError);
  });
});
