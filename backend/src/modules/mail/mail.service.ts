import { Injectable, Logger } from '@nestjs/common';
import * as nodemailer from 'nodemailer';

/**
 * Kirim email. Prioritas penyedia:
 *  1. SMTP (mis. Gmail) bila SMTP_USER dan SMTP_PASS diisi
 *  2. Resend (HTTP API) bila RESEND_API_KEY diisi
 *  3. Tanpa keduanya: isi email hanya dicetak di log server (mode pengembangan)
 * Kegagalan kirim TIDAK pernah menggagalkan proses pemanggil.
 */
@Injectable()
export class MailService {
  private readonly logger = new Logger('Mail');

  async send(to: string, subject: string, text: string, html?: string): Promise<boolean> {
    const { SMTP_USER, SMTP_PASS, RESEND_API_KEY } = process.env;
    if (SMTP_USER && SMTP_PASS) return this.viaSmtp(to, subject, text, html);
    if (RESEND_API_KEY) return this.viaResend(RESEND_API_KEY, to, subject, text, html);
    this.logger.log(`(email tidak dikirim, belum ada SMTP/Resend) ke=${to} | ${subject}\n${text}`);
    return false;
  }

  private async viaSmtp(to: string, subject: string, text: string, html?: string) {
    try {
      const port = Number(process.env.SMTP_PORT ?? 465);
      const transport = nodemailer.createTransport({
        host: process.env.SMTP_HOST ?? 'smtp.gmail.com',
        port,
        secure: port === 465,
        auth: { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS },
      });
      await transport.sendMail({
        from: process.env.MAIL_FROM ?? `GymFit <${process.env.SMTP_USER}>`,
        to,
        subject,
        text,
        ...(html ? { html } : {}),
      });
      return true;
    } catch (e) {
      this.logger.warn(`Kirim email (SMTP) gagal: ${(e as Error).message}`);
      return false;
    }
  }

  private async viaResend(key: string, to: string, subject: string, text: string, html?: string) {
    try {
      const res = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          from: process.env.MAIL_FROM ?? 'GymFit <onboarding@resend.dev>',
          to: [to],
          subject,
          text,
          ...(html ? { html } : {}),
        }),
      });
      if (!res.ok) {
        this.logger.warn(`Kirim email (Resend) gagal (${res.status}): ${await res.text().catch(() => '')}`);
        return false;
      }
      return true;
    } catch (e) {
      this.logger.warn(`Kirim email (Resend) gagal: ${(e as Error).message}`);
      return false;
    }
  }
}
