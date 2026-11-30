import { ApiProperty } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsEmail, IsNotEmpty, IsString, Matches } from 'class-validator';

export class VerificarCodigoRecuperacionDto {
  @ApiProperty({
    example: 'usuario@correo.com',
    description:
      'Correo electrónico con el que se solicitó el código de recuperación',
  })
  @Transform(({ value }: { value: unknown }): string =>
    typeof value === 'string' ? value.trim().toLowerCase() : '',
  )
  @IsEmail({}, { message: 'El formato de correo no es válido' })
  @IsNotEmpty({ message: 'El correo es obligatorio' })
  correo!: string;

  @ApiProperty({
    example: '482910',
    description: 'Código OTP numérico de 6 dígitos recibido por correo',
  })
  @Transform(({ value }: { value: unknown }): string =>
    typeof value === 'string' ? value.trim() : '',
  )
  @IsString({ message: 'El código debe ser una cadena de texto' })
  @Matches(/^\d{6}$/, {
    message: 'El código de verificación debe tener exactamente 6 dígitos',
  })
  codigo!: string;
}
