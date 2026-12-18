import {
  IsEmail,
  IsIn,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
  MinLength,
} from 'class-validator';

export class RegisterDto {
  @IsString()
  @MinLength(2)
  name: string;

  @IsEmail()
  email: string;

  @IsString()
  @MinLength(6)
  password: string;

  @IsOptional()
  @IsString()
  phone?: string;

  /** ADMIN tidak bisa mendaftar sendiri (dibuat lewat seed/admin). */
  @IsOptional()
  @IsIn(['MEMBER', 'TRAINER'])
  role?: 'MEMBER' | 'TRAINER';

  /** Wajib untuk TRAINER: cabang tempat bertugas. */
  @IsOptional()
  @IsString()
  gymId?: string;

  @IsOptional()
  @IsString()
  specialization?: string;
}

export class LoginDto {
  /** Email atau nomor HP. */
  @IsString()
  identifier: string;

  @IsString()
  password: string;
}

export class GoogleLoginDto {
  @IsOptional()
  @IsString()
  idToken?: string;

  @IsOptional()
  @IsString()
  accessToken?: string;
}

export class ForgotPasswordDto {
  @IsEmail()
  email: string;
}

export class VerifyOtpDto extends ForgotPasswordDto {
  @Matches(/^\d{6}$/, { message: 'OTP harus 6 digit' })
  otp: string;
}

export class ResetPasswordDto {
  @IsString()
  resetToken: string;

  @IsString()
  @MinLength(6)
  @MaxLength(72)
  password: string;
}
