import { Injectable, Logger } from '@nestjs/common';

/**
 * Kirim email notifikasi status pendaftaran.
 * Memakai Resend (HTTP API, tanpa library tambahan) bila RESEND_API_KEY diisi.
 * Bila kosong, email hanya dicatat di log server (mode pengembangan) —
 * pendaftaran tetap berjalan normal. Kegagalan kirim TIDAK pernah menggagalkan proses.
 */
@Injectable()
export class MailService {
  private readonly logger = new Logger('Mail');

  async send(to: string, subject: string, text: string): Promise<boolean> {
    const key = process.env.RESEND_API_KEY;
    if (!key) {
      this.logger.log(`(email tidak dikirim, RESEND_API_KEY kosong) ke=${to} | ${subject}\n${text}`);
      return false;
    }
    try {
      const res = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          from: process.env.MAIL_FROM ?? 'GymFit <onboarding@resend.dev>',
          to: [to],
          subject,
          text,
        }),
      });
      if (!res.ok) {
        this.logger.warn(`Kirim email gagal (${res.status}): ${await res.text().catch(() => '')}`);
        return false;
      }
      return true;
    } catch (e) {
      this.logger.warn(`Kirim email gagal: ${(e as Error).message}`);
      return false;
    }
  }
}
