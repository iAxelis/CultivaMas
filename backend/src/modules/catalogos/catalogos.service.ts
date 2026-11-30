import { Injectable, HttpStatus } from '@nestjs/common';
import { AccionAuditoria, TipoUnidad } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';
import { AuditService } from '../../prisma/audit.service';
import {
  CreateCultivoDto,
  CultivoResponseDto,
} from './dto/cultivo-response.dto';
import {
  CreateVariedadDto,
  VariedadResponseDto,
} from './dto/variedad-response.dto';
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
   * Limpia las entradas de caché asociadas a cultivos y variedades.
   */
  private invalidarCacheCultivos(): void {
    for (const key of this.cache.keys()) {
      if (key.startsWith('cultivos:') || key.startsWith('variedades:')) {
        this.cache.delete(key);
      }
    }
  }

  /**
   * Catálogo de Cultivos agrícolas (globales del sistema + propios de la empresa).
   */
  async obtenerCultivos(
    activo?: boolean,
    empresaId?: number,
  ): Promise<CultivoResponseDto[]> {
    const cacheKey =
      empresaId !== undefined
        ? `cultivos:${empresaId}:${String(activo)}`
        : `cultivos:${String(activo)}`;
    return this.cachedQuery(cacheKey, async () => {
      const cultivos = await this.prisma.cultivo.findMany({
        where: {
          ...(activo !== undefined ? { activo } : {}),
          ...(empresaId !== undefined
            ? { OR: [{ empresaId: null }, { empresaId }] }
            : {}),
        },
        ...(empresaId !== undefined
          ? {
              include: {
                variedades: {
                  where: {
                    ...(activo !== undefined ? { activo } : { activo: true }),
                    OR: [{ empresaId: null }, { empresaId }],
                  },
                  orderBy: { nombre: 'asc' },
                },
              },
            }
          : {}),
        orderBy: { nombre: 'asc' },
      });

      if (empresaId === undefined) {
        return cultivos;
      }

      return cultivos.map((c) => {
        const rawVars = (
          c as unknown as {
            variedades?: Array<{
              id: number;
              empresaId?: number | null;
              cultivoId: number;
              nombre: string;
              descripcion: string | null;
              duracionCicloDias: number | null;
              activo: boolean;
            }>;
          }
        ).variedades;

        return {
          id: c.id,
          empresaId: c.empresaId ?? null,
          esPersonalizado: (c.empresaId ?? null) !== null,
          nombre: c.nombre,
          nombreCientifico: c.nombreCientifico,
          descripcion: c.descripcion,
          activo: c.activo,
          ...(rawVars
            ? {
                variedades: rawVars.map((v) => ({
                  id: v.id,
                  empresaId: v.empresaId ?? null,
                  esPersonalizada: (v.empresaId ?? null) !== null,
                  cultivoId: v.cultivoId,
                  nombre: v.nombre,
                  descripcion: v.descripcion,
                  duracionCicloDias: v.duracionCicloDias,
                  activo: v.activo,
                })),
              }
            : {}),
        };
      });
    });
  }

  /**
   * Catálogo de Variedades por cultivo o generales (globales + propias de la empresa).
   */
  async obtenerVariedades(
    cultivoId?: number,
    activo?: boolean,
    empresaId?: number,
  ): Promise<VariedadResponseDto[]> {
    const cacheKey =
      empresaId !== undefined
        ? `variedades:${empresaId}:${cultivoId ?? 'all'}:${String(activo)}`
        : `variedades:${cultivoId ?? 'all'}:${String(activo)}`;
    return this.cachedQuery(cacheKey, async () => {
      if (cultivoId) {
        const cultivo = await this.prisma.cultivo.findUnique({
          where: { id: cultivoId },
        });
        const visible =
          cultivo &&
          (empresaId === undefined ||
            (cultivo.empresaId ?? null) === null ||
            cultivo.empresaId === empresaId);
        EntityValidationUtil.assertExists(
          visible ? cultivo : null,
          'Cultivo no encontrado',
        );
      }

      const variedades = await this.prisma.variedad.findMany({
        where: {
          ...(cultivoId ? { cultivoId } : {}),
          ...(activo !== undefined ? { activo } : {}),
          ...(empresaId !== undefined
            ? { OR: [{ empresaId: null }, { empresaId }] }
            : {}),
        },
        orderBy: { nombre: 'asc' },
      });

      if (empresaId === undefined) {
        return variedades;
      }

      return variedades.map((v) => ({
        id: v.id,
        empresaId: v.empresaId ?? null,
        esPersonalizada: (v.empresaId ?? null) !== null,
        cultivoId: v.cultivoId,
        nombre: v.nombre,
        descripcion: v.descripcion,
        duracionCicloDias: v.duracionCicloDias,
        activo: v.activo,
      }));
    });
  }

  /**
   * Crea un cultivo personalizado para la empresa autenticada.
   * Si se proporciona `variedadInicial`, crea la variedad inicial en la misma operación.
   */
  async crearCultivo(
    empresaId: number,
    dto: CreateCultivoDto,
  ): Promise<CultivoResponseDto> {
    const nombreNorm = dto.nombre.trim();
    const existente = await this.prisma.cultivo.findFirst({
      where: {
        nombre: nombreNorm,
        OR: [{ empresaId: null }, { empresaId }],
      },
    });

    if (existente) {
      throw new DomainError(
        CodigoError.CONFLICTO,
        `Ya existe el cultivo "${nombreNorm}" en el catálogo.`,
        HttpStatus.CONFLICT,
      );
    }

    const creado = await this.prisma.$transaction(async (tx) => {
      const cultivo = await tx.cultivo.create({
        data: {
          empresaId,
          nombre: nombreNorm,
          nombreCientifico: dto.nombreCientifico?.trim() || null,
          descripcion: dto.descripcion?.trim() || null,
          activo: true,
        },
      });

      const variedadesCreadas: VariedadResponseDto[] = [];
      const varNombre = dto.variedadInicial?.trim();
      if (varNombre) {
        const variedad = await tx.variedad.create({
          data: {
            empresaId,
            cultivoId: cultivo.id,
            nombre: varNombre,
            descripcion: dto.descripcion?.trim() || null,
            duracionCicloDias: dto.duracionCicloDias ?? null,
            activo: true,
          },
        });
        variedadesCreadas.push({
          id: variedad.id,
          empresaId: variedad.empresaId,
          esPersonalizada: true,
          cultivoId: variedad.cultivoId,
          nombre: variedad.nombre,
          descripcion: variedad.descripcion,
          duracionCicloDias: variedad.duracionCicloDias,
          activo: variedad.activo,
        });
      }

      return {
        id: cultivo.id,
        empresaId: cultivo.empresaId,
        esPersonalizado: true,
        nombre: cultivo.nombre,
        nombreCientifico: cultivo.nombreCientifico,
        descripcion: cultivo.descripcion,
        activo: cultivo.activo,
        variedades: variedadesCreadas,
      };
    });

    this.invalidarCacheCultivos();
    return creado;
  }

  /**
   * Crea una variedad personalizada para un cultivo (global o propio de la empresa).
   */
  async crearVariedad(
    empresaId: number,
    cultivoId: number,
    dto: CreateVariedadDto,
  ): Promise<VariedadResponseDto> {
    const cultivo = await this.prisma.cultivo.findFirst({
      where: {
        id: cultivoId,
        activo: true,
        OR: [{ empresaId: null }, { empresaId }],
      },
    });
    EntityValidationUtil.assertExists(cultivo, 'Cultivo no encontrado');

    const nombreNorm = dto.nombre.trim();
    const existente = await this.prisma.variedad.findFirst({
      where: {
        cultivoId,
        nombre: nombreNorm,
        OR: [{ empresaId: null }, { empresaId }],
      },
    });

    if (existente) {
      throw new DomainError(
        CodigoError.CONFLICTO,
        `Ya existe la variedad "${nombreNorm}" para este cultivo.`,
        HttpStatus.CONFLICT,
      );
    }

    const creada = await this.prisma.variedad.create({
      data: {
        empresaId,
        cultivoId,
        nombre: nombreNorm,
        descripcion: dto.descripcion?.trim() || null,
        duracionCicloDias: dto.duracionCicloDias ?? null,
        activo: true,
      },
    });

    this.invalidarCacheCultivos();
    return {
      id: creada.id,
      empresaId: creada.empresaId,
      esPersonalizada: true,
      cultivoId: creada.cultivoId,
      nombre: creada.nombre,
      descripcion: creada.descripcion,
      duracionCicloDias: creada.duracionCicloDias,
      activo: creada.activo,
    };
  }

  /**
   * Elimina un cultivo personalizado de la empresa si no tiene variedades usadas en ciclos.
   */
  async eliminarCultivo(empresaId: number, id: number): Promise<void> {
    const cultivo = await this.prisma.cultivo.findUnique({
      where: { id },
    });
    EntityValidationUtil.assertExists(cultivo, 'Cultivo no encontrado');

    if (cultivo.empresaId === null) {
      throw new DomainError(
        CodigoError.PETICION_INVALIDA,
        'No se pueden eliminar los cultivos globales del sistema.',
        HttpStatus.BAD_REQUEST,
      );
    }
    if (cultivo.empresaId !== empresaId) {
      EntityValidationUtil.assertExists(null, 'Cultivo no encontrado');
    }

    const ciclosAsociados = await this.prisma.cicloProduccion.count({
      where: {
        variedad: { cultivoId: id },
      },
    });
    if (ciclosAsociados > 0) {
      throw new DomainError(
        CodigoError.CONFLICTO,
        'No se puede eliminar un cultivo que ya tiene ciclos registrados.',
        HttpStatus.CONFLICT,
      );
    }

    await this.prisma.$transaction([
      this.prisma.variedad.deleteMany({
        where: { cultivoId: id, empresaId },
      }),
      this.prisma.cultivo.delete({
        where: { id },
      }),
    ]);

    this.invalidarCacheCultivos();
  }

  /**
   * Elimina una variedad personalizada de la empresa si no está asociada a ciclos.
   */
  async eliminarVariedad(empresaId: number, id: number): Promise<void> {
    const variedad = await this.prisma.variedad.findUnique({
      where: { id },
    });
    EntityValidationUtil.assertExists(variedad, 'Variedad no encontrada');

    if (variedad.empresaId === null) {
      throw new DomainError(
        CodigoError.PETICION_INVALIDA,
        'No se pueden eliminar las variedades globales del sistema.',
        HttpStatus.BAD_REQUEST,
      );
    }
    if (variedad.empresaId !== empresaId) {
      EntityValidationUtil.assertExists(null, 'Variedad no encontrada');
    }

    const ciclosAsociados = await this.prisma.cicloProduccion.count({
      where: { variedadId: id },
    });
    if (ciclosAsociados > 0) {
      throw new DomainError(
        CodigoError.CONFLICTO,
        'No se puede eliminar una variedad que ya tiene ciclos registrados.',
        HttpStatus.CONFLICT,
      );
    }

    await this.prisma.variedad.delete({
      where: { id },
    });

    this.invalidarCacheCultivos();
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
