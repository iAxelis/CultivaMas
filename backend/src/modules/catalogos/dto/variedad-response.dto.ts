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

export class CreateVariedadDto {
  @ApiProperty({
    example: 'Poinsett 76',
    description: 'Nombre de la variedad agrícola (2 a 100 caracteres)',
  })
  @IsString({
    message: 'El nombre de la variedad debe ser una cadena de texto',
  })
  @IsNotEmpty({ message: 'El nombre de la variedad es obligatorio' })
  @MinLength(2, {
    message: 'El nombre de la variedad debe tener al menos 2 caracteres',
  })
  @MaxLength(100, {
    message: 'El nombre de la variedad no puede exceder los 100 caracteres',
  })
  nombre!: string;

  @ApiPropertyOptional({
    example: 'Variedad resistente de fruto uniforme',
    description: 'Descripción o notas de la variedad (opcional)',
  })
  @IsOptional()
  @IsString({ message: 'La descripción debe ser una cadena de texto' })
  @MaxLength(500, {
    message: 'La descripción no puede exceder los 500 caracteres',
  })
  descripcion?: string;

  @ApiPropertyOptional({
    example: 75,
    description: 'Duración estimada del ciclo en días (opcional)',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt({ message: 'La duración en días debe ser un número entero' })
  @Min(1, { message: 'La duración en días debe ser al menos 1 día' })
  @Max(3650, { message: 'La duración en días no puede exceder 3650 días' })
  duracionCicloDias?: number;
}

export class VariedadResponseDto {
  @ApiProperty({ example: 1, description: 'ID de la variedad' })
  id!: number;

  @ApiPropertyOptional({
    type: Number,
    example: 1,
    nullable: true,
    description:
      'ID de la empresa propietaria (null si es variedad global del sistema)',
  })
  empresaId?: number | null;

  @ApiPropertyOptional({
    example: false,
    description: 'Indica si la variedad fue creada por la empresa autenticada',
  })
  esPersonalizada?: boolean;

  @ApiProperty({ example: 1, description: 'ID del cultivo al que pertenece' })
  cultivoId!: number;

  @ApiProperty({ example: 'Saladette', description: 'Nombre de la variedad' })
  nombre!: string;

  @ApiPropertyOptional({
    type: String,
    example: 'Variedad determinada de alto rendimiento',
    nullable: true,
    description: 'Descripción de características agronómicas',
  })
  descripcion!: string | null;

  @ApiPropertyOptional({
    type: Number,
    example: 90,
    nullable: true,
    description: 'Duración estimada del ciclo en días',
  })
  duracionCicloDias!: number | null;

  @ApiProperty({
    example: true,
    description: 'Indica si la variedad está activa',
  })
  activo!: boolean;
}
