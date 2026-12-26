import { BadGatewayException, Injectable, Logger } from '@nestjs/common';
import { createHash, timingSafeEqual } from 'crypto';

/** Payload notifikasi / hasil cek status Midtrans (hanya field yang dipakai). */
export type MidtransPayload = Record<string, any> & {
  order_id?: string;
  status_code?: string;
  gross_amount?: string;
  signature_key?: string;
  transaction_status?: string;
  fraud_status?: string;
};

export type PaymentOutcome = 'PAID' | 'PENDING' | 'FAILED';

/**
 * Klien Midtrans Snap tanpa dependensi tambahan (memakai fetch bawaan Node).
 * Env: MIDTRANS_SERVER_KEY, MIDTRANS_IS_PRODUCTION ("true" untuk live).
 */
@Injectable()
export class MidtransService {
  private readonly log = new Logger(MidtransService.name);

  private get serverKey() {
    return (process.env.MIDTRANS_SERVER_KEY ?? '').trim();
  }
  private get isProduction() {
    return (process.env.MIDTRANS_IS_PRODUCTION ?? '').trim() === 'true';
  }
  get configured() {
    return this.serverKey.length > 0;
  }
  /** Halaman tujuan setelah user selesai di Midtrans (menggantikan example.com bawaan Midtrans). */
  private get finishUrl() {
    return (
      process.env.PAYMENT_FINISH_URL ?? 'https://progres-aplikasi.vercel.app/payments/finish'
    ).trim();
  }
  private get snapUrl() {
    return this.isProduction
      ? 'https://app.midtrans.com/snap/v1/transactions'
      : 'https://app.sandbox.midtrans.com/snap/v1/transactions';
  }
  private get apiBase() {
    return this.isProduction ? 'https://api.midtrans.com' : 'https://api.sandbox.midtrans.com';
  }
  private get authHeader() {
    return 'Basic ' + Buffer.from(`${this.serverKey}:`).toString('base64');
  }

  /** Buat transaksi Snap. Mengembalikan token dan URL halaman bayar. */
  async createSnap(input: {
    orderId: string;
    amount: number;
    itemId: string;
    itemName: string;
    customer: { name: string; email: string; phone?: string | null };
    expiryMinutes?: number;
  }): Promise<{ token: string; redirectUrl: string }> {
    const body = {
      transaction_details: { order_id: input.orderId, gross_amount: input.amount },
      item_details: [
        { id: input.itemId.slice(0, 50), price: input.amount, quantity: 1, name: input.itemName.slice(0, 50) },
      ],
      customer_details: {
        first_name: input.customer.name.slice(0, 50),
        email: input.customer.email,
        ...(input.customer.phone ? { phone: input.customer.phone } : {}),
      },
      expiry: { unit: 'minutes', duration: input.expiryMinutes ?? 60 },
      callbacks: { finish: this.finishUrl },
    };
    let res: Response;
    try {
      res = await fetch(this.snapUrl, {
        method: 'POST',
        headers: {
          Accept: 'application/json',
          'Content-Type': 'application/json',
          Authorization: this.authHeader,
        },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(15000),
      });
    } catch (e) {
      this.log.error(`Snap tidak terjangkau: ${(e as Error).message}`);
      throw new BadGatewayException('Layanan pembayaran tidak dapat dihubungi. Coba lagi sebentar.');
    }
    const data: any = await res.json().catch(() => ({}));
    if (!res.ok || !data.token || !data.redirect_url) {
      this.log.error(`Snap gagal (${res.status}): ${JSON.stringify(data)}`);
      throw new BadGatewayException('Gagal membuat transaksi pembayaran. Coba lagi sebentar.');
    }
    return { token: data.token, redirectUrl: data.redirect_url };
  }

  /** Status transaksi dari Midtrans (sumber kebenaran). null bila order belum ada di Midtrans. */
  async getStatus(orderId: string): Promise<MidtransPayload | null> {
    let res: Response;
    try {
      res = await fetch(`${this.apiBase}/v2/${encodeURIComponent(orderId)}/status`, {
        headers: { Accept: 'application/json', Authorization: this.authHeader },
        signal: AbortSignal.timeout(15000),
      });
    } catch (e) {
      this.log.error(`Cek status gagal: ${(e as Error).message}`);
      throw new BadGatewayException('Gagal mengecek status pembayaran.');
    }
    const data: MidtransPayload = await res.json().catch(() => ({}));
    // Midtrans membalas HTTP 200 dengan status_code "404" bila order belum dibayar/dibuka.
    if (res.status === 404 || data.status_code === '404') return null;
    if (!res.ok && !data.transaction_status) {
      this.log.error(`Cek status ditolak (${res.status}): ${JSON.stringify(data)}`);
      throw new BadGatewayException('Gagal mengecek status pembayaran.');
    }
    return data;
  }

  /** signature_key = SHA512(order_id + status_code + gross_amount + ServerKey) */
  verifySignature(p: MidtransPayload): boolean {
    if (!this.configured || !p.order_id || !p.status_code || !p.gross_amount || !p.signature_key) {
      return false;
    }
    const expected = createHash('sha512')
      .update(`${p.order_id}${p.status_code}${p.gross_amount}${this.serverKey}`)
      .digest('hex');
    const a = Buffer.from(expected);
    const b = Buffer.from(String(p.signature_key));
    return a.length === b.length && timingSafeEqual(a, b);
  }

  static resolve(p: MidtransPayload): PaymentOutcome {
    switch (p.transaction_status) {
      case 'settlement':
        return 'PAID';
      case 'capture':
        return p.fraud_status === 'challenge' ? 'PENDING' : p.fraud_status === 'deny' ? 'FAILED' : 'PAID';
      case 'deny':
      case 'cancel':
      case 'expire':
      case 'failure':
        return 'FAILED';
      default:
        return 'PENDING';
    }
  }
}
