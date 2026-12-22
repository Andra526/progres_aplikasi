import { Module } from '@nestjs/common';
import { GymMembershipsController } from './gym-memberships.controller';
import { GymMembershipsService } from './gym-memberships.service';
import { MidtransService } from './midtrans.service';
import { PaymentsController } from './payments.controller';

@Module({
  controllers: [GymMembershipsController, PaymentsController],
  providers: [GymMembershipsService, MidtransService],
  exports: [GymMembershipsService],
})
export class GymMembershipsModule {}
