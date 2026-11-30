import { Test, TestingModule } from '@nestjs/testing';
import { CatalogosController } from './catalogos.controller';
import { CatalogosService } from './catalogos.service';
import { TipoUnidad } from '@prisma/client';

describe('CatalogosController', () => {
  let controller: CatalogosController;

  const mockCatalogosService = {
    obtenerCultivos: jest.fn(),
    crearCultivo: jest.fn(),
    eliminarCultivo: jest.fn(),
    obtenerVariedades: jest.fn(),
    crearVariedad: jest.fn(),
    eliminarVariedad: jest.fn(),
    obtenerTiposSuelo: jest.fn(),
    obtenerUnidadesMedida: jest.fn(),
    obtenerTiposActividad: jest.fn(),
    obtenerMotivosMerma: jest.fn(),
    obtenerCategoriasGasto: jest.fn(),
    crearCategoriaGasto: jest.fn(),
    eliminarCategoriaGasto: jest.fn(),
  };

  beforeEach(async () => {
    jest.clearAllMocks();

    const module: TestingModule = await Test.createTestingModule({
      controllers: [CatalogosController],
      providers: [
        { provide: CatalogosService, useValue: mockCatalogosService },
      ],
    }).compile();

    controller = module.get<CatalogosController>(CatalogosController);
  });

  it('debe estar definido', () => {
    expect(controller).toBeDefined();
  });

  it('debe delegar obtenerCultivos', async () => {
    mockCatalogosService.obtenerCultivos.mockResolvedValue([
      { id: 1, nombre: 'Tomate' },
    ]);
    const res = await controller.obtenerCultivos(true, 5);
    expect(mockCatalogosService.obtenerCultivos).toHaveBeenCalledWith(true, 5);
    expect(res).toHaveLength(1);
  });

  it('debe delegar crearCultivo y eliminarCultivo', async () => {
    mockCatalogosService.crearCultivo.mockResolvedValue({
      id: 10,
      nombre: 'Pepino',
      esPersonalizado: true,
    });
    const creado = await controller.crearCultivo(5, {
      nombre: 'Pepino',
      variedadInicial: 'Poinsett 76',
      duracionCicloDias: 70,
    });
    expect(mockCatalogosService.crearCultivo).toHaveBeenCalledWith(5, {
      nombre: 'Pepino',
      variedadInicial: 'Poinsett 76',
      duracionCicloDias: 70,
    });
    expect(creado.id).toBe(10);

    mockCatalogosService.eliminarCultivo.mockResolvedValue(undefined);
    await controller.eliminarCultivo(5, 10);
    expect(mockCatalogosService.eliminarCultivo).toHaveBeenCalledWith(5, 10);
  });

  it('debe delegar obtenerVariedadesPorCultivo', async () => {
    mockCatalogosService.obtenerVariedades.mockResolvedValue([
      { id: 1, nombre: 'Saladette' },
    ]);
    const res = await controller.obtenerVariedadesPorCultivo(1, true, 5);
    expect(mockCatalogosService.obtenerVariedades).toHaveBeenCalledWith(
      1,
      true,
      5,
    );
    expect(res).toHaveLength(1);
  });

  it('debe delegar crearVariedad y eliminarVariedad', async () => {
    mockCatalogosService.crearVariedad.mockResolvedValue({
      id: 51,
      cultivoId: 1,
      nombre: 'Río Grande',
      esPersonalizada: true,
    });
    const creada = await controller.crearVariedad(5, 1, {
      nombre: 'Río Grande',
      duracionCicloDias: 110,
    });
    expect(mockCatalogosService.crearVariedad).toHaveBeenCalledWith(5, 1, {
      nombre: 'Río Grande',
      duracionCicloDias: 110,
    });
    expect(creada.id).toBe(51);

    mockCatalogosService.eliminarVariedad.mockResolvedValue(undefined);
    await controller.eliminarVariedad(5, 51);
    expect(mockCatalogosService.eliminarVariedad).toHaveBeenCalledWith(5, 51);
  });

  it('debe delegar obtenerTiposSuelo', async () => {
    mockCatalogosService.obtenerTiposSuelo.mockResolvedValue([
      { id: 1, nombre: 'Franco' },
    ]);
    const res = await controller.obtenerTiposSuelo();
    expect(mockCatalogosService.obtenerTiposSuelo).toHaveBeenCalled();
    expect(res).toHaveLength(1);
  });

  it('debe delegar obtenerUnidadesMedida con filtro de tipo', async () => {
    mockCatalogosService.obtenerUnidadesMedida.mockResolvedValue([
      { id: 1, codigo: 'KG' },
    ]);
    const res = await controller.obtenerUnidadesMedida({
      tipo: TipoUnidad.PESO,
    });
    expect(mockCatalogosService.obtenerUnidadesMedida).toHaveBeenCalledWith(
      TipoUnidad.PESO,
    );
    expect(res).toHaveLength(1);
  });

  it('debe delegar obtenerTiposActividad', async () => {
    mockCatalogosService.obtenerTiposActividad.mockResolvedValue([
      { id: 1, nombre: 'Poda' },
    ]);
    const res = await controller.obtenerTiposActividad(true);
    expect(mockCatalogosService.obtenerTiposActividad).toHaveBeenCalledWith(
      true,
    );
    expect(res).toHaveLength(1);
  });

  it('debe delegar obtenerMotivosMerma', async () => {
    mockCatalogosService.obtenerMotivosMerma.mockResolvedValue([
      { id: 1, nombre: 'Granizo' },
    ]);
    const res = await controller.obtenerMotivosMerma(true);
    expect(mockCatalogosService.obtenerMotivosMerma).toHaveBeenCalledWith(true);
    expect(res).toHaveLength(1);
  });

  it('debe delegar obtenerCategoriasGasto pasando el empresaId del tenant autenticado', async () => {
    mockCatalogosService.obtenerCategoriasGasto.mockResolvedValue([
      { id: 1, nombre: 'Insumos' },
    ]);
    const res = await controller.obtenerCategoriasGasto(10);
    expect(mockCatalogosService.obtenerCategoriasGasto).toHaveBeenCalledWith(
      10,
    );
    expect(res).toHaveLength(1);
  });

  it('debe delegar crearCategoriaGasto pasando el empresaId del tenant y DTO', async () => {
    const dto = { nombre: 'Empaques Biodegradables' };
    mockCatalogosService.crearCategoriaGasto.mockResolvedValue({
      id: 5,
      nombre: 'Empaques Biodegradables',
    });
    const res = await controller.crearCategoriaGasto(10, dto);
    expect(mockCatalogosService.crearCategoriaGasto).toHaveBeenCalledWith(
      10,
      dto,
    );
    expect(res.id).toBe(5);
  });

  it('debe delegar eliminarCategoriaGasto pasando el tenant y el identificador', async () => {
    await controller.eliminarCategoriaGasto(10, 5);
    expect(mockCatalogosService.eliminarCategoriaGasto).toHaveBeenCalledWith(
      10,
      5,
    );
  });
});
