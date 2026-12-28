import { IsEmail, Matches } from 'class-validator';

export class SendRegisterOtpDto {
  @IsEmail()
  email: string;
}

export class VerifyRegisterOtpDto extends SendRegisterOtpDto {
  @Matches(/^\d{6}$/, { message: 'OTP harus 6 digit' })
  otp: string;
}
