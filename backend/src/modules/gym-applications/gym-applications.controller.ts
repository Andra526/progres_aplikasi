import { Body, Controller, HttpCode, Post, Req, UploadedFiles, UseInterceptors } from '@nestjs/common';
import { FilesInterceptor } from '@nestjs/platform-express';
import { Public } from '../../common/decorators/public.decorator';
import { imageUploadOptions } from '../../common/utils/upload';
import { SendRegisterOtpDto, VerifyRegisterOtpDto } from './dto/email-otp.dto';
import { RegisterGymDto } from './dto/register-gym.dto';
import { EmailVerificationService } from './email-verification.service';
import { GymApplicationsService } from './gym-applications.service';

@Controller('gym-applications')
export class GymApplicationsController {
  constructor(
    private readonly service: GymApplicationsService,
    private readonly verification: EmailVerificationService,
  ) {}

  /** Langkah 1: kirim OTP 6 digit ke email pendaftar. */
  @Public()
  @Post('send-otp')
  @HttpCode(200)
  sendOtp(@Body() dto: SendRegisterOtpDto, @Req() req: { ip?: string }) {
    return this.verification.request(dto.email, req.ip ?? 'unknown');
  }

  /** Langkah 2: periksa OTP; bila benar, kembalikan verificationToken untuk pendaftaran. */
  @Public()
  @Post('verify-otp')
  @HttpCode(200)
  verifyOtp(@Body() dto: VerifyRegisterOtpDto) {
    return this.verification.verify(dto.email, dto.otp);
  }

  /** Publik (multipart/form-data): daftar pemilik + gym baru, field file: "images". */
  @Public()
  @Post()
  @UseInterceptors(FilesInterceptor('images', 6, imageUploadOptions))
  register(
    @Body() dto: RegisterGymDto,
    @UploadedFiles() files: Express.Multer.File[] = [],
    @Req() req: { ip?: string },
  ) {
    return this.service.register(dto, files ?? [], req.ip ?? 'unknown');
  }
}
