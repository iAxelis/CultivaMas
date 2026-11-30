import { ApiProperty } from '@nestjs/swagger';

export class VerificarCodigoResponseDto {
  @ApiProperty({ example: true })
  valido!: boolean;

  @ApiProperty({
    example: 'a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90',
    description:
      'Token uniuso de corta duración habilitado tras validar el código OTP',
  })
  tokenCambio!: string;

  @ApiProperty({
    example:
      'Código verificado correctamente. Ahora puedes definir tu nueva contraseña.',
  })
  mensaje!: string;
}
