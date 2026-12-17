import { Module } from '@nestjs/common';
import { GymsController } from './gyms.controller';
import { GymsService } from './gyms.service';
import { SuperadminGymsController } from './superadmin-gyms.controller';
import { SuperadminGymsService } from './superadmin-gyms.service';

@Module({
  controllers: [GymsController, SuperadminGymsController],
  providers: [GymsService, SuperadminGymsService],
  exports: [GymsService],
})
export class GymsModule {}
