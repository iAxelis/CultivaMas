import { Test, TestingModule } from '@nestjs/testing';
import { AccionAuditoria, TipoUnidad } from '@prisma/client';
import { CatalogosService } from './catalogos.service';
import { PrismaService } from '../../prisma/prisma.service';
import { AuditService } from '../../prisma/audit.service';
import { CreateCategoriaGastoDto } from './dto/categoria-gasto.dto';
import { DomainError } from '../../common/errors/domain.error';
import { CodigoError } from '../../common/errors/codigos-error.enum';

describe('CatalogosService (RN-047, RN-048)', () => {
  let service: CatalogosService;

  const mockPrismaService = {
    cultivo: {
      findMany: jest.fn(),
      findUnique: jest.fn(),
    },
    variedad: {
      findMany: jest.fn(),
    },
    tipoSuelo: {
      findMany: jest.fn(),
    },
    unidadMedida: {
      findMany: jest.fn(),
    },
    tipoActividad: {
      findMany: jest.fn(),
    },
    motivoMerma: {
      findMany: jest.fn(),
    },
    categoriaGasto: {
      findMany: jest.fn(),
      findUnique: jest.fn(),
      findFirst: jest.fn(),
      create: jest.fn(),
      delete: jest.fn(),
    },
    $transaction: jest.fn(),
  };

  const mockAuditService = {
    registrar: jest.fn().mockResolvedValue(undefined),
  };

  beforeEach(async () => {
    jest.clearAllMocks();
    mockPrismaService.$transaction.mockImplementation(
      (cb: (tx: typeof mockPrismaService) => Promise<unknown>) =>
        cb(mockPrismaService),
    );

    const module: TestingModule = await Test.createTestingModule({
      providers: [
        CatalogosService,
        { provide: PrismaService, useValue: mockPrismaService },
        { provide: AuditService, useValue: mockAuditService },
      ],
    }).compile();

    service = module.get<CatalogosService>(CatalogosService);
  });

  it('debe estar definido', () => {
    expect(service).toBeDefined();
  });

  describe('catálogos globales de solo lectura', () => {
    it('debe consultar cultivos', async () => {
      mockPrismaService.cultivo.findMany.mockResolvedValue([
        { id: 1, nombre: 'Tomate', activo: true },
      ]);
      const res = await service.obtenerCultivos(true);
      expect(res).toHaveLength(1);
      expect(res[0].nombre).toBe('Tomate');
    });

    it('debe consultar variedades de un cultivo existente', async () => {
      mockPrismaService.cultivo.findUnique.mockResolvedValue({ id: 1 });
      mockPrismaService.variedad.findMany.mockResolvedValue([
        { id: 1, cultivoId: 1, nombre: 'Saladette', activo: true },
      ]);
      const res = await service.obtenerVariedades(1, true);
      expect(res).toHaveLength(1);
      expect(res[0].nombre).toBe('Saladette');
    });

    it('debe arrojar 404 al consultar variedades de un cultivo inexistente', async () => {
      mockPrismaService.cultivo.findUnique.mockResolvedValue(null);
      await expect(service.obtenerVariedades(99)).rejects.toThrow(DomainError);
    });

    it('debe consultar tipos de suelo', async () => {
      mockPrismaService.tipoSuelo.findMany.mockResolvedValue([
        { id: 1, nombre: 'Franco' },
      ]);
      const res = await service.obtenerTiposSuelo();
      expect(res).toHaveLength(1);
      expect(res[0].nombre).toBe('Franco');
    });

    it('debe consultar unidades de medida y convertir factorABase a string', async () => {
      mockPrismaService.unidadMedida.findMany.mockResolvedValue([
        {
          id: 1,
          codigo: 'HECTAREA',
          nombre: 'Hectárea',
          tipo: TipoUnidad.AREA,
          factorABase: 10000.0,
        },
      ]);
      const res = await service.obtenerUnidadesMedida(TipoUnidad.AREA);
      expect(res).toHaveLength(1);
      expect(res[0].tipo).toBe(TipoUnidad.AREA);
      expect(res[0].factorABase).toBe('10000');
    });

    it('debe consultar tipos de actividad', async () => {
      mockPrismaService.tipoActividad.findMany.mockResolvedValue([
        { id: 1, nombre: 'Riego', activo: true },
      ]);
      const res = await service.obtenerTiposActividad();
      expect(res).toHaveLength(1);
      expect(res[0].nombre).toBe('Riego');
    });

    it('debe consultar motivos de merma', async () => {
      mockPrismaService.motivoMerma.findMany.mockResolvedValue([
        { id: 1, nombre: 'Plaga', activo: true },
      ]);
      const res = await service.obtenerMotivosMerma();
      expect(res).toHaveLength(1);
      expect(res[0].nombre).toBe('Plaga');
    });
  });

  describe('categorías de gasto híbridas (RN-047, RN-048)', () => {
    it('debe fusionar categorías globales (null) con las del tenant en un árbol de 2 niveles', async () => {
      mockPrismaService.categoriaGasto.findMany.mockResolvedValue([
        {
          id: 1,
          empresaId: null, // Global
          categoriaPadreId: null,
          nombre: 'Insumos',
          descripcion: 'Insumos agrícolas',
          activo: true,
          hijas: [
            {
              id: 2,
              empresaId: null,
              categoriaPadreId: 1,
              nombre: 'Semillas',
              descripcion: null,
              activo: true,
            },
            {
              id: 10,
              empresaId: 5, // Personalizada del tenant
              categoriaPadreId: 1,
              nombre: 'Biofertilizantes Propios',
              descripcion: null,
              activo: true,
            },
          ],
        },
        {
          id: 2,
          empresaId: null,
          categoriaPadreId: 1,
          nombre: 'Semillas',
          descripcion: null,
          activo: true,
          hijas: [],
        },
        {
          id: 10,
          empresaId: 5,
          categoriaPadreId: 1,
          nombre: 'Biofertilizantes Propios',
          descripcion: null,
          activo: true,
          hijas: [],
        },
      ]);

      const res = await service.obtenerCategoriasGasto(5);

      // Solo devuelve la raíz en el primer nivel
      expect(res).toHaveLength(1);
      expect(res[0].id).toBe(1);
      expect(res[0].esPersonalizada).toBe(false);
      expect(res[0].subcategorias).toHaveLength(2);
      expect(res[0].subcategorias![0].esPersonalizada).toBe(false);
      expect(res[0].subcategorias![1].esPersonalizada).toBe(true);
    });

    it('debe crear una categoría raíz personalizada con éxito y registrar auditoría', async () => {
      mockPrismaService.categoriaGasto.findFirst.mockResolvedValue(null);
      mockPrismaService.categoriaGasto.create.mockResolvedValue({
        id: 20,
        empresaId: 5,
        categoriaPadreId: null,
        nombre: 'Servicios de Maquila',
        descripcion: 'Cosecha mecanizada externa',
        activo: true,
      });

      const dto: CreateCategoriaGastoDto = {
        nombre: 'Servicios de Maquila',
        descripcion: 'Cosecha mecanizada externa',
      };

      const res = await service.crearCategoriaGasto(5, dto);

      expect(res.id).toBe(20);
      expect(res.esPersonalizada).toBe(true);
      expect(mockAuditService.registrar).toHaveBeenCalledWith(
        expect.objectContaining({
          empresaId: 5,
          entidad: 'categoria_gasto',
          entidadId: 20,
          accion: AccionAuditoria.CREAR,
        }),
        expect.anything(),
      );
    });

    it('debe crear una subcategoría de nivel 2 si el padre es de nivel 1', async () => {
      mockPrismaService.categoriaGasto.findUnique.mockResolvedValue({
        id: 1,
        empresaId: null,
        categoriaPadreId: null, // Nivel 1 (raíz)
        activo: true,
      });
      mockPrismaService.categoriaGasto.findFirst.mockResolvedValue(null);
      mockPrismaService.categoriaGasto.create.mockResolvedValue({
        id: 21,
        empresaId: 5,
        categoriaPadreId: 1,
        nombre: 'Composta Bocashi',
        descripcion: null,
        activo: true,
      });

      const dto: CreateCategoriaGastoDto = {
        nombre: 'Composta Bocashi',
        categoriaPadreId: 1,
      };

      const res = await service.crearCategoriaGasto(5, dto);

      expect(res.id).toBe(21);
      expect(res.categoriaPadreId).toBe(1);
      expect(res.esPersonalizada).toBe(true);
    });

    it('debe rechazar con 400 PETICION_INVALIDA si se intenta crear un 3er nivel (RN-048)', async () => {
      mockPrismaService.categoriaGasto.findUnique.mockResolvedValue({
        id: 2,
        empresaId: null,
        categoriaPadreId: 1, // Ya tiene padre -> es nivel 2
        activo: true,
      });

      const dto: CreateCategoriaGastoDto = {
        nombre: 'Semilla Criolla',
        categoriaPadreId: 2,
      };

      await expect(service.crearCategoriaGasto(5, dto)).rejects.toThrow(
        DomainError,
      );
      try {
        await service.crearCategoriaGasto(5, dto);
      } catch (e: unknown) {
        const err = e as DomainError;
        expect(err.code).toBe(CodigoError.PETICION_INVALIDA);
        expect(err.getStatus()).toBe(400);
        expect(err.message).toContain('RN-048');
      }
    });

    it('debe rechazar con 404 si la categoría padre no existe o es de otra empresa', async () => {
      mockPrismaService.categoriaGasto.findUnique.mockResolvedValue({
        id: 99,
        empresaId: 88, // Pertenece a otra empresa
        categoriaPadreId: null,
        activo: true,
      });

      const dto: CreateCategoriaGastoDto = {
        nombre: 'Subcategoría Inválida',
        categoriaPadreId: 99,
      };

      await expect(service.crearCategoriaGasto(5, dto)).rejects.toThrow(
        DomainError,
      );
      try {
        await service.crearCategoriaGasto(5, dto);
      } catch (e: unknown) {
        const err = e as DomainError;
        expect(err.code).toBe(CodigoError.RECURSO_NO_ENCONTRADO);
        expect(err.getStatus()).toBe(404);
      }
    });

    it('debe rechazar con 409 CONFLICTO si ya existe una categoría activa con el mismo nombre en ese nivel', async () => {
      mockPrismaService.categoriaGasto.findFirst.mockResolvedValue({
        id: 3,
        nombre: 'Mano de Obra',
      });

      const dto: CreateCategoriaGastoDto = {
        nombre: 'Mano de Obra',
      };

      await expect(service.crearCategoriaGasto(5, dto)).rejects.toThrow(
        DomainError,
      );
      try {
        await service.crearCategoriaGasto(5, dto);
      } catch (e: unknown) {
        const err = e as DomainError;
        expect(err.code).toBe(CodigoError.CONFLICTO);
        expect(err.getStatus()).toBe(409);
      }
    });

    it('elimina una categoría personalizada sin dependencias y registra auditoría', async () => {
      mockPrismaService.categoriaGasto.findUnique.mockResolvedValue({
        id: 20,
        empresaId: 5,
        categoriaPadreId: null,
        nombre: 'Servicios de Maquila',
        activo: true,
        hijas: [],
        _count: { gastos: 0 },
      });

      await service.eliminarCategoriaGasto(5, 20);

      expect(mockPrismaService.categoriaGasto.delete).toHaveBeenCalledWith({
        where: { id: 20 },
      });
      expect(mockAuditService.registrar).toHaveBeenCalledWith(
        expect.objectContaining({
          empresaId: 5,
          entidad: 'categoria_gasto',
          entidadId: 20,
          accion: AccionAuditoria.ELIMINAR,
        }),
        expect.anything(),
      );
    });

    it('protege categorías del sistema y de otras empresas', async () => {
      mockPrismaService.categoriaGasto.findUnique
        .mockResolvedValueOnce({
          id: 1,
          empresaId: null,
          activo: true,
          hijas: [],
          _count: { gastos: 0 },
        })
        .mockResolvedValueOnce({
          id: 9,
          empresaId: 88,
          activo: true,
          hijas: [],
          _count: { gastos: 0 },
        });
      await expect(service.eliminarCategoriaGasto(5, 1)).rejects.toMatchObject({
        code: CodigoError.RECURSO_NO_ENCONTRADO,
      });
      await expect(service.eliminarCategoriaGasto(5, 9)).rejects.toMatchObject({
        code: CodigoError.RECURSO_NO_ENCONTRADO,
      });
      expect(mockPrismaService.categoriaGasto.delete).not.toHaveBeenCalled();
    });

    it('rechaza eliminar una categoría con gastos o subcategorías', async () => {
      mockPrismaService.categoriaGasto.findUnique.mockResolvedValue({
        id: 20,
        empresaId: 5,
        activo: true,
        hijas: [],
        _count: { gastos: 1 },
      });

      await expect(service.eliminarCategoriaGasto(5, 20)).rejects.toMatchObject(
        {
          code: CodigoError.CONFLICTO,
        },
      );
      expect(mockPrismaService.categoriaGasto.delete).not.toHaveBeenCalled();
    });

    it('rechaza eliminar una categoría que contiene subcategorías', async () => {
      mockPrismaService.categoriaGasto.findUnique.mockResolvedValue({
        id: 20,
        empresaId: 5,
        activo: true,
        hijas: [{ id: 21 }],
        _count: { gastos: 0 },
      });

      await expect(service.eliminarCategoriaGasto(5, 20)).rejects.toMatchObject(
        {
          code: CodigoError.CONFLICTO,
        },
      );
      expect(mockPrismaService.categoriaGasto.delete).not.toHaveBeenCalled();
    });

    it('cachea catálogos globales en memoria e invalida categorías por empresa al crear o eliminar', async () => {
      mockPrismaService.cultivo.findMany.mockResolvedValue([
        { id: 1, nombre: 'Tomate', activo: true },
      ]);

      await service.obtenerCultivos(true);
      await service.obtenerCultivos(true);
      expect(mockPrismaService.cultivo.findMany).toHaveBeenCalledTimes(1);

      mockPrismaService.categoriaGasto.findMany.mockResolvedValue([
        {
          id: 1,
          empresaId: null,
          categoriaPadreId: null,
          nombre: 'Insumos',
          descripcion: null,
          activo: true,
          hijas: [],
        },
      ]);
      await service.obtenerCategoriasGasto(5);
      await service.obtenerCategoriasGasto(5);
      expect(mockPrismaService.categoriaGasto.findMany).toHaveBeenCalledTimes(
        1,
      );

      mockPrismaService.categoriaGasto.findFirst.mockResolvedValue(null);
      mockPrismaService.categoriaGasto.create.mockResolvedValue({
        id: 22,
        empresaId: 5,
        categoriaPadreId: null,
        nombre: 'Riego tecnificado',
        descripcion: null,
        activo: true,
      });

      await service.crearCategoriaGasto(5, { nombre: 'Riego tecnificado' });
      await service.obtenerCategoriasGasto(5);
      expect(mockPrismaService.categoriaGasto.findMany).toHaveBeenCalledTimes(
        2,
      );

      mockPrismaService.categoriaGasto.findUnique.mockResolvedValue({
        id: 22,
        empresaId: 5,
        categoriaPadreId: null,
        nombre: 'Riego tecnificado',
        activo: true,
        hijas: [],
        _count: { gastos: 0 },
      });
      await service.eliminarCategoriaGasto(5, 22);
      await service.obtenerCategoriasGasto(5);
      expect(mockPrismaService.categoriaGasto.findMany).toHaveBeenCalledTimes(
        3,
      );
    });
  });

  describe('Cultivos y Variedades personalizados (Multi-tenant)', () => {
    beforeEach(() => {
      mockPrismaService.cultivo.findFirst = jest.fn();
      mockPrismaService.cultivo.create = jest.fn();
      mockPrismaService.cultivo.delete = jest.fn();
      mockPrismaService.variedad.findFirst = jest.fn();
      mockPrismaService.variedad.findUnique = jest.fn();
      mockPrismaService.variedad.create = jest.fn();
      mockPrismaService.variedad.delete = jest.fn();
      mockPrismaService.variedad.deleteMany = jest.fn();
      mockPrismaService.cicloProduccion = { count: jest.fn() };
      mockPrismaService.$transaction = jest.fn((cbOrArray: unknown) => {
        if (typeof cbOrArray === 'function') {
          return (cbOrArray as (tx: typeof mockPrismaService) => unknown)(
            mockPrismaService,
          );
        }
        return Promise.all(cbOrArray as Promise<unknown>[]);
      });
    });

    it('crea un cultivo personalizado junto con su variedad inicial en una transacción', async () => {
      mockPrismaService.cultivo.findFirst.mockResolvedValue(null);
      mockPrismaService.cultivo.create.mockResolvedValue({
        id: 10,
        empresaId: 5,
        nombre: 'Pepino',
        nombreCientifico: 'Cucumis sativus',
        descripcion: 'Pepino de mesa',
        activo: true,
      });
      mockPrismaService.variedad.create.mockResolvedValue({
        id: 50,
        empresaId: 5,
        cultivoId: 10,
        nombre: 'Poinsett 76',
        descripcion: 'Pepino de mesa',
        duracionCicloDias: 70,
        activo: true,
      });

      const res = await service.crearCultivo(5, {
        nombre: 'Pepino',
        nombreCientifico: 'Cucumis sativus',
        descripcion: 'Pepino de mesa',
        variedadInicial: 'Poinsett 76',
        duracionCicloDias: 70,
      });

      expect(res.id).toBe(10);
      expect(res.esPersonalizado).toBe(true);
      expect(res.variedades).toHaveLength(1);
      expect(res.variedades?.[0].nombre).toBe('Poinsett 76');
      expect(res.variedades?.[0].duracionCicloDias).toBe(70);
    });

    it('rechaza con 409 CONFLICTO si el cultivo ya existe en catálogo global o de la empresa', async () => {
      mockPrismaService.cultivo.findFirst.mockResolvedValue({
        id: 1,
        empresaId: null,
        nombre: 'Tomate',
      });

      await expect(
        service.crearCultivo(5, { nombre: 'Tomate' }),
      ).rejects.toMatchObject({
        code: CodigoError.CONFLICTO,
      });
    });

    it('crea una variedad personalizada para un cultivo existente', async () => {
      mockPrismaService.cultivo.findFirst.mockResolvedValue({
        id: 1,
        empresaId: null,
        nombre: 'Tomate',
        activo: true,
      });
      mockPrismaService.variedad.findFirst.mockResolvedValue(null);
      mockPrismaService.variedad.create.mockResolvedValue({
        id: 51,
        empresaId: 5,
        cultivoId: 1,
        nombre: 'Río Grande',
        descripcion: 'Determinado',
        duracionCicloDias: 110,
        activo: true,
      });

      const res = await service.crearVariedad(5, 1, {
        nombre: 'Río Grande',
        descripcion: 'Determinado',
        duracionCicloDias: 110,
      });

      expect(res.id).toBe(51);
      expect(res.esPersonalizada).toBe(true);
      expect(res.nombre).toBe('Río Grande');
    });

    it('impide eliminar un cultivo global o con ciclos asociados', async () => {
      mockPrismaService.cultivo.findUnique.mockResolvedValue({
        id: 1,
        empresaId: null,
        nombre: 'Tomate',
      });

      await expect(service.eliminarCultivo(5, 1)).rejects.toMatchObject({
        code: CodigoError.PETICION_INVALIDA,
      });

      mockPrismaService.cultivo.findUnique.mockResolvedValue({
        id: 10,
        empresaId: 5,
        nombre: 'Pepino',
      });
      mockPrismaService.cicloProduccion.count.mockResolvedValue(2);

      await expect(service.eliminarCultivo(5, 10)).rejects.toMatchObject({
        code: CodigoError.CONFLICTO,
      });
    });
  });
});
