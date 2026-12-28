import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { MailModule } from '../mail/mail.module';
import { EmailVerificationService } from './email-verification.service';
import { GymApplicationsController } from './gym-applications.controller';
import { GymApplicationsService } from './gym-applications.service';

@Module({
  imports: [AuthModule, MailModule],
  controllers: [GymApplicationsController],
  providers: [GymApplicationsService, EmailVerificationService],
})
export class GymApplicationsModule {}
