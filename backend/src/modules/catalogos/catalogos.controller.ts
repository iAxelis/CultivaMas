import {
  Controller,
  Delete,
  Get,
  Post,
  Body,
  Param,
  Query,
  ParseIntPipe,
  ParseBoolPipe,
  HttpStatus,
  HttpCode,
} from '@nestjs/common';
import {
  ApiTags,
  ApiOperation,
  ApiResponse,
  ApiBearerAuth,
  ApiQuery,
} from '@nestjs/swagger';
import { CatalogosService } from './catalogos.service';
import {
  CreateCultivoDto,
  CultivoResponseDto,
} from './dto/cultivo-response.dto';
import {
  CreateVariedadDto,
  VariedadResponseDto,
} from './dto/variedad-response.dto';
import { TipoSueloResponseDto } from './dto/tipo-suelo-response.dto';
import {
  FiltroUnidadMedidaDto,
  UnidadMedidaResponseDto,
} from './dto/unidad-medida-response.dto';
import { TipoActividadResponseDto } from './dto/tipo-actividad-response.dto';
import { MotivoMermaResponseDto } from './dto/motivo-merma-response.dto';
import {
  CreateCategoriaGastoDto,
  CategoriaGastoResponseDto,
} from './dto/categoria-gasto.dto';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { RequirePermisos } from '../../common/decorators/require-permisos.decorator';

@ApiTags('Catálogos')
@ApiBearerAuth('JWT-auth')
@Controller('catalogos')
export class CatalogosController {
  constructor(private readonly catalogosService: CatalogosService) {}

  @Get('cultivos')
  @ApiOperation({
    summary:
      'Consultar catálogo de cultivos agrícolas (globales + propios de la empresa)',
  })
  @ApiQuery({ name: 'activo', required: false, type: Boolean })
  @ApiResponse({ status: 200, type: [CultivoResponseDto] })
  async obtenerCultivos(
    @Query('activo', new ParseBoolPipe({ optional: true })) activo?: boolean,
    @CurrentUser('empresaId') empresaId?: number,
  ): Promise<CultivoResponseDto[]> {
    return this.catalogosService.obtenerCultivos(activo, empresaId);
  }

  @Post('cultivos')
  @RequirePermisos('catalogo:administrar')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({
    summary:
      'Crear cultivo personalizado de la empresa (opcionalmente con variedad inicial)',
  })
  @ApiResponse({ status: 201, type: CultivoResponseDto })
  @ApiResponse({ status: 409, description: 'Cultivo duplicado' })
  async crearCultivo(
    @CurrentUser('empresaId') empresaId: number,
    @Body() dto: CreateCultivoDto,
  ): Promise<CultivoResponseDto> {
    return this.catalogosService.crearCultivo(empresaId, dto);
  }

  @Delete('cultivos/:id')
  @RequirePermisos('catalogo:administrar')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({
    summary: 'Eliminar cultivo personalizado de la empresa',
  })
  @ApiResponse({ status: 204, description: 'Cultivo eliminado' })
  @ApiResponse({
    status: 400,
    description: 'Es global o tiene ciclos asociados',
  })
  @ApiResponse({ status: 404, description: 'Cultivo no encontrado' })
  async eliminarCultivo(
    @CurrentUser('empresaId') empresaId: number,
    @Param('id', ParseIntPipe) id: number,
  ): Promise<void> {
    await this.catalogosService.eliminarCultivo(empresaId, id);
  }

  @Get('cultivos/:id/variedades')
  @ApiOperation({
    summary:
      'Consultar variedades asociadas a un cultivo específico (globales + propias de la empresa)',
  })
  @ApiQuery({ name: 'activo', required: false, type: Boolean })
  @ApiResponse({ status: 200, type: [VariedadResponseDto] })
  @ApiResponse({ status: 404, description: 'Cultivo no encontrado' })
  async obtenerVariedadesPorCultivo(
    @Param('id', ParseIntPipe) cultivoId: number,
    @Query('activo', new ParseBoolPipe({ optional: true })) activo?: boolean,
    @CurrentUser('empresaId') empresaId?: number,
  ): Promise<VariedadResponseDto[]> {
    return this.catalogosService.obtenerVariedades(
      cultivoId,
      activo,
      empresaId,
    );
  }

  @Post('cultivos/:id/variedades')
  @RequirePermisos('catalogo:administrar')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({
    summary: 'Crear variedad personalizada para un cultivo de la empresa',
  })
  @ApiResponse({ status: 201, type: VariedadResponseDto })
  @ApiResponse({ status: 404, description: 'Cultivo no encontrado' })
  @ApiResponse({ status: 409, description: 'Variedad duplicada' })
  async crearVariedad(
    @CurrentUser('empresaId') empresaId: number,
    @Param('id', ParseIntPipe) cultivoId: number,
    @Body() dto: CreateVariedadDto,
  ): Promise<VariedadResponseDto> {
    return this.catalogosService.crearVariedad(empresaId, cultivoId, dto);
  }

  @Delete('variedades/:id')
  @RequirePermisos('catalogo:administrar')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({
    summary: 'Eliminar variedad personalizada de la empresa',
  })
  @ApiResponse({ status: 204, description: 'Variedad eliminada' })
  @ApiResponse({
    status: 400,
    description: 'Es global o tiene ciclos asociados',
  })
  @ApiResponse({ status: 404, description: 'Variedad no encontrada' })
  async eliminarVariedad(
    @CurrentUser('empresaId') empresaId: number,
    @Param('id', ParseIntPipe) id: number,
  ): Promise<void> {
    await this.catalogosService.eliminarVariedad(empresaId, id);
  }

  @Get('tipos-suelo')
  @ApiOperation({ summary: 'Consultar catálogo de tipos agrológicos de suelo' })
  @ApiResponse({ status: 200, type: [TipoSueloResponseDto] })
  async obtenerTiposSuelo(): Promise<TipoSueloResponseDto[]> {
    return this.catalogosService.obtenerTiposSuelo();
  }

  @Get('unidades-medida')
  @ApiOperation({
    summary:
      'Consultar catálogo de unidades de medida (filtrable por tipo: PESO, VOLUMEN, AREA, TIEMPO, CONTEO)',
  })
  @ApiResponse({ status: 200, type: [UnidadMedidaResponseDto] })
  async obtenerUnidadesMedida(
    @Query() filtro: FiltroUnidadMedidaDto,
  ): Promise<UnidadMedidaResponseDto[]> {
    return this.catalogosService.obtenerUnidadesMedida(filtro.tipo);
  }

  @Get('tipos-actividad')
  @ApiOperation({
    summary: 'Consultar catálogo de tipos de actividad agrícola',
  })
  @ApiQuery({ name: 'activo', required: false, type: Boolean })
  @ApiResponse({ status: 200, type: [TipoActividadResponseDto] })
  async obtenerTiposActividad(
    @Query('activo', new ParseBoolPipe({ optional: true })) activo?: boolean,
  ): Promise<TipoActividadResponseDto[]> {
    return this.catalogosService.obtenerTiposActividad(activo);
  }

  @Get('motivos-merma')
  @ApiOperation({ summary: 'Consultar catálogo de motivos de merma o pérdida' })
  @ApiQuery({ name: 'activo', required: false, type: Boolean })
  @ApiResponse({ status: 200, type: [MotivoMermaResponseDto] })
  async obtenerMotivosMerma(
    @Query('activo', new ParseBoolPipe({ optional: true })) activo?: boolean,
  ): Promise<MotivoMermaResponseDto[]> {
    return this.catalogosService.obtenerMotivosMerma(activo);
  }

  @Get('categorias-gasto')
  @ApiOperation({
    summary:
      'Consultar árbol de categorías de gasto (globales del sistema + personalizadas de la empresa, RN-047)',
    description:
      'Retorna el catálogo jerárquico de gastos de máximo dos niveles (raíces y subcategorías hijas) disponible para la empresa autenticada.',
  })
  @ApiResponse({ status: 200, type: [CategoriaGastoResponseDto] })
  async obtenerCategoriasGasto(
    @CurrentUser('empresaId') empresaId: number,
  ): Promise<CategoriaGastoResponseDto[]> {
    return this.catalogosService.obtenerCategoriasGasto(empresaId);
  }

  @RequirePermisos('catalogo:administrar')
  @Post('categorias-gasto')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({
    summary:
      'Crear una categoría o subcategoría de gasto personalizada para la empresa (RN-047, RN-048)',
    description:
      'Permite agregar categorías propias al árbol. Valida estrictamente la RN-048: máximo 2 niveles (no permite crear subcategorías de una subcategoría). Requiere permiso catalogo:administrar.',
  })
  @ApiResponse({ status: 201, type: CategoriaGastoResponseDto })
  @ApiResponse({
    status: 400,
    description: 'La categoría padre ya es de segundo nivel (RN-048)',
  })
  @ApiResponse({ status: 404, description: 'Categoría padre no encontrada' })
  @ApiResponse({
    status: 409,
    description: 'Ya existe una categoría con ese nombre en este nivel',
  })
  async crearCategoriaGasto(
    @CurrentUser('empresaId') empresaId: number,
    @Body() dto: CreateCategoriaGastoDto,
  ): Promise<CategoriaGastoResponseDto> {
    return this.catalogosService.crearCategoriaGasto(empresaId, dto);
  }

  @RequirePermisos('catalogo:administrar')
  @Delete('categorias-gasto/:id')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({
    summary: 'Eliminar una categoría de gasto personalizada sin movimientos',
    description:
      'Solo permite eliminar categorías personalizadas de la empresa que no tengan gastos asociados ni subcategorías.',
  })
  @ApiResponse({ status: 204, description: 'Categoría eliminada' })
  @ApiResponse({
    status: 404,
    description: 'Categoría no encontrada o no pertenece a la empresa',
  })
  @ApiResponse({
    status: 409,
    description: 'La categoría tiene gastos asociados o subcategorías',
  })
  async eliminarCategoriaGasto(
    @CurrentUser('empresaId') empresaId: number,
    @Param('id', ParseIntPipe) id: number,
  ): Promise<void> {
    await this.catalogosService.eliminarCategoriaGasto(empresaId, id);
  }
}
