import { Body, Controller, Get, Header, HttpCode, Post } from '@nestjs/common';
import { Public } from '../../common/decorators/public.decorator';
import { GymMembershipsService } from './gym-memberships.service';
import type { MidtransPayload } from './midtrans.service';

/** Halaman sederhana yang dilihat user setelah selesai di halaman bayar Midtrans. */
const FINISH_PAGE = `<!doctype html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Pembayaran Diterima - GymFit</title>
<style>
  :root { color-scheme: light dark; }
  body { margin:0; min-height:100vh; display:flex; align-items:center; justify-content:center;
         font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif; background:#0d0d0d; color:#fff; }
  .card { max-width:380px; margin:24px; padding:32px 28px; text-align:center; background:#1c1c1c; border-radius:20px; }
  .ico { width:64px; height:64px; margin:0 auto 16px; border-radius:50%; background:#c8f03c; color:#0d0d0d;
         display:flex; align-items:center; justify-content:center; font-size:34px; font-weight:700; }
  h1 { margin:0 0 8px; font-size:22px; }
  p { margin:0 0 20px; color:#b5b5b5; line-height:1.5; font-size:15px; }
  button { background:#c8f03c; color:#0d0d0d; border:0; border-radius:12px; padding:12px 22px; font-size:15px; font-weight:700; cursor:pointer; }
</style>
</head>
<body>
  <div class="card">
    <div class="ico">&#10003;</div>
    <h1>Pembayaran diterima</h1>
    <p>Terima kasih! Kembali ke aplikasi GymFit. Status membership kamu akan diperbarui otomatis dalam beberapa detik.</p>
    <button onclick="window.close()">Tutup halaman ini</button>
  </div>
</body>
</html>`;

/** Webhook Midtrans. Isi di dashboard: Settings > Payment > Notification URL. */
@Controller('payments')
export class PaymentsController {
  constructor(private readonly memberships: GymMembershipsService) {}

  @Public()
  @Get('finish')
  @Header('Content-Type', 'text/html; charset=utf-8')
  finish() {
    return FINISH_PAGE;
  }

  @Public()
  @Post('midtrans/notification')
  @HttpCode(200)
  midtrans(@Body() body: MidtransPayload) {
    return this.memberships.handleNotification(body);
  }
}
