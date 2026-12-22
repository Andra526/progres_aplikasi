import { Body, Controller, HttpCode, Post } from '@nestjs/common';
import { Public } from '../../common/decorators/public.decorator';
import { GymMembershipsService } from './gym-memberships.service';
import type { MidtransPayload } from './midtrans.service';

/** Webhook Midtrans. Isi di dashboard: Settings > Payment > Notification URL. */
@Controller('payments')
export class PaymentsController {
  constructor(private readonly memberships: GymMembershipsService) {}

  @Public()
  @Post('midtrans/notification')
  @HttpCode(200)
  midtrans(@Body() body: MidtransPayload) {
    return this.memberships.handleNotification(body);
  }
}
