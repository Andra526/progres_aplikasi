import { IsEmail, IsOptional, IsString, MinLength } from 'class-validator';

/** Superadmin membuat cabang baru; akun admin cabang (3 field terakhir) boleh dikosongkan. */
export class CreateGymBySuperadminDto {
  @IsString() @MinLength(3) name: string;
  @IsString() @MinLength(2) city: string;
  @IsString() @MinLength(5) address: string;
  @IsOptional() @IsString() openHours?: string;
  @IsOptional() @IsString() phone?: string;

  @IsOptional() @IsString() @MinLength(2) adminName?: string;
  @IsOptional() @IsEmail() adminEmail?: string;
  @IsOptional() @IsString() @MinLength(6) adminPassword?: string;
}
