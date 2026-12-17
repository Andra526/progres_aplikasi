import { Module } from '@nestjs/common';
import { MailModule } from '../mail/mail.module';
import { SuperadminController, TrainerApplicationsController } from './trainer-applications.controller';
import { TrainerApplicationsService } from './trainer-applications.service';

@Module({
  imports: [MailModule],
  controllers: [TrainerApplicationsController, SuperadminController],
  providers: [TrainerApplicationsService],
})
export class TrainerApplicationsModule {}
