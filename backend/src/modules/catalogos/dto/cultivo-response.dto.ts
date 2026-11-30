import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { VariedadResponseDto } from './variedad-response.dto';

export class CreateCultivoDto {
  @ApiProperty({
    example: 'Pepino',
    description: 'Nombre comercial del cultivo (2 a 100 caracteres)',
  })
  @IsString({ message: 'El nombre del cultivo debe ser una cadena de texto' })
  @IsNotEmpty({ message: 'El nombre del cultivo es obligatorio' })
  @MinLength(2, {
    message: 'El nombre del cultivo debe tener al menos 2 caracteres',
  })
  @MaxLength(100, {
    message: 'El nombre del cultivo no puede exceder los 100 caracteres',
  })
  nombre!: string;

  @ApiPropertyOptional({
    example: 'Cucumis sativus',
    description: 'Nombre científico botánico (opcional)',
  })
  @IsOptional()
  @IsString({ message: 'El nombre científico debe ser una cadena de texto' })
  @MaxLength(150, {
    message: 'El nombre científico no puede exceder los 150 caracteres',
  })
  nombreCientifico?: string;

  @ApiPropertyOptional({
    example: 'Hortaliza de ciclo corto para consumo en fresco',
    description: 'Descripción agronómica (opcional)',
  })
  @IsOptional()
  @IsString({ message: 'La descripción debe ser una cadena de texto' })
  @MaxLength(500, {
    message: 'La descripción no puede exceder los 500 caracteres',
  })
  descripcion?: string;

  @ApiPropertyOptional({
    example: 'Poinsett 76',
    description:
      'Nombre de la variedad inicial para dejar el cultivo listo para sembrar en un ciclo (opcional)',
  })
  @IsOptional()
  @IsString({ message: 'La variedad inicial debe ser una cadena de texto' })
  @MinLength(2, {
    message: 'La variedad inicial debe tener al menos 2 caracteres',
  })
  @MaxLength(100, {
    message: 'La variedad inicial no puede exceder los 100 caracteres',
  })
  variedadInicial?: string;

  @ApiPropertyOptional({
    example: 75,
    description: 'Duración estimada del ciclo en días para la variedad inicial',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt({ message: 'La duración en días debe ser un número entero' })
  @Min(1, { message: 'La duración en días debe ser al menos 1 día' })
  @Max(3650, { message: 'La duración en días no puede exceder 3650 días' })
  duracionCicloDias?: number;
}

export class CultivoResponseDto {
  @ApiProperty({ example: 1, description: 'ID del cultivo' })
  id!: number;

  @ApiPropertyOptional({
    type: Number,
    example: 1,
    nullable: true,
    description:
      'ID de la empresa propietaria (null si es un cultivo global del sistema)',
  })
  empresaId?: number | null;

  @ApiPropertyOptional({
    example: false,
    description: 'Indica si el cultivo fue creado por la empresa autenticada',
  })
  esPersonalizado?: boolean;

  @ApiProperty({
    example: 'Tomate',
    description: 'Nombre comercial del cultivo',
  })
  nombre!: string;

  @ApiPropertyOptional({
    type: String,
    example: 'Solanum lycopersicum',
    nullable: true,
    description: 'Nombre científico botánico',
  })
  nombreCientifico!: string | null;

  @ApiPropertyOptional({
    type: String,
    example: 'Cultivo hortícola de fruto',
    nullable: true,
    description: 'Descripción agronómica',
  })
  descripcion!: string | null;

  @ApiProperty({
    example: true,
    description: 'Indica si el cultivo está activo',
  })
  activo!: boolean;

  @ApiPropertyOptional({
    type: () => [VariedadResponseDto],
    description: 'Variedades activas visibles para la empresa en este cultivo',
  })
  variedades?: VariedadResponseDto[];
}
