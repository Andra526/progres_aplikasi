import { BadRequestException, Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as bcrypt from 'bcryptjs';
import { createHmac, randomBytes, randomInt } from 'crypto';
import { PrismaService } from '../../database/prisma/prisma.service';
import { MailService } from '../mail/mail.service';
import { otpEmail } from '../mail/otp-email';

const TTL = 5 * 60_000;
const INVALID = 'Kode OTP salah atau sudah kedaluwarsa';

@Injectable()
export class PasswordResetService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly mail: MailService,
    private readonly config: ConfigService,
  ) {}

  private hash(value: string) {
    return createHmac('sha256', this.config.get<string>('jwtSecret')!).update(value).digest('hex');
  }

  private find(email: string) {
    return this.prisma.user.findUnique({ where: { email: email.trim().toLowerCase() } });
  }

  /** Respons selalu sama agar tidak membocorkan email mana yang terdaftar. */
  async request(email: string) {
    const reply = { message: 'Jika email terdaftar, kode OTP sudah dikirim.' };
    const user = await this.find(email);
    if (!user) return reply;

    const now = new Date();
    const old = await this.prisma.passwordReset.findUnique({ where: { userId: user.id } });
    const sameWindow = !!old && now.getTime() - old.windowStart.getTime() < 3_600_000;
    // jeda 60 detik, maksimal 5 kode per jam
    if (old && (now.getTime() - old.sentAt.getTime() < 60_000 || (sameWindow && old.sentCount >= 5))) {
      return reply;
    }

    const otp = randomInt(0, 1_000_000).toString().padStart(6, '0');
    const data = {
      otpHash: this.hash(`${user.id}:${otp}`),
      tokenHash: null,
      expiresAt: new Date(now.getTime() + TTL),
      attempts: 0,
      sentAt: now,
      sentCount: sameWindow ? old.sentCount + 1 : 1,
      windowStart: sameWindow ? old.windowStart : now,
    };
    await this.prisma.passwordReset.upsert({
      where: { userId: user.id },
      create: { userId: user.id, ...data },
      update: data,
    });
    // di-await: di serverless (Vercel) proses bisa dihentikan setelah respons terkirim
    const mail = otpEmail({ otp, purpose: 'reset', minutes: TTL / 60_000 });
    await this.mail.send(user.email, mail.subject, mail.text, mail.html);
    return reply;
  }

  async verify(email: string, otp: string) {
    const user = await this.find(email);
    if (!user) throw new BadRequestException(INVALID);
    const live = { userId: user.id, expiresAt: { gt: new Date() }, otpHash: { not: null } };
    // hitung percobaan secara atomik, maksimal 5 per kode
    const tried = await this.prisma.passwordReset.updateMany({
      where: { ...live, attempts: { lt: 5 } },
      data: { attempts: { increment: 1 } },
    });
    if (!tried.count) throw new BadRequestException(`${INVALID}. Minta kode baru.`);

    const resetToken = randomBytes(32).toString('hex');
    // OTP langsung dihapus saat cocok, sehingga hanya bisa dipakai sekali
    const used = await this.prisma.passwordReset.updateMany({
      where: { userId: user.id, otpHash: this.hash(`${user.id}:${otp}`) },
      data: { otpHash: null, tokenHash: this.hash(resetToken), expiresAt: new Date(Date.now() + TTL) },
    });
    if (!used.count) throw new BadRequestException(INVALID);
    return { resetToken };
  }

  async reset(resetToken: string, password: string) {
    const where = { tokenHash: this.hash(resetToken), expiresAt: { gt: new Date() } };
    const row = await this.prisma.passwordReset.findFirst({ where });
    const passwordHash = await bcrypt.hash(password, 10);
    await this.prisma.$transaction(async (tx) => {
      const used = await tx.passwordReset.updateMany({ where, data: { tokenHash: null } });
      if (!row || !used.count) {
        throw new BadRequestException('Sesi reset sudah berakhir. Ulangi dari awal.');
      }
      await tx.user.update({ where: { id: row.userId }, data: { passwordHash } });
    });
    return { message: 'Password berhasil diperbarui' };
  }
}
