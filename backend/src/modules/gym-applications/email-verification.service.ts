import {
  BadRequestException,
  ConflictException,
  HttpException,
  HttpStatus,
  Injectable,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createHmac, randomBytes, randomInt } from 'crypto';
import { PrismaService } from '../../database/prisma/prisma.service';
import { MailService } from '../mail/mail.service';
import { otpEmail } from '../mail/otp-email';

const OTP_TTL = 10 * 60_000; // OTP berlaku 10 menit
const TOKEN_TTL = 30 * 60_000; // bukti verifikasi berlaku 30 menit
const RESEND_GAP = 60_000; // jeda minimal antar kirim
const MAX_PER_HOUR = 5; // maksimal kode per email per jam
const MAX_ATTEMPTS = 5; // salah tebak per kode
const IP_WINDOW = 60 * 60_000;
const IP_MAX = 20; // permintaan kode per IP per jam (cegah spam ke banyak email)
const INVALID = 'Kode OTP salah atau sudah kedaluwarsa';

/**
 * Verifikasi email saat daftar gym: kirim OTP 6 digit -> pengguna memasukkan OTP ->
 * email terverifikasi (dapat verificationToken sekali pakai) -> akun dibuat aktif.
 */
@Injectable()
export class EmailVerificationService {
  private readonly ipHits = new Map<string, number[]>();

  constructor(
    private readonly prisma: PrismaService,
    private readonly mail: MailService,
    private readonly config: ConfigService,
  ) {}

  private normalize(email: string) {
    return email.trim().toLowerCase();
  }

  private hash(value: string) {
    return createHmac('sha256', this.config.get<string>('jwtSecret')!).update(value).digest('hex');
  }

  private throttleIp(ip: string) {
    const now = Date.now();
    const recent = (this.ipHits.get(ip) ?? []).filter((t) => now - t < IP_WINDOW);
    if (recent.length >= IP_MAX) {
      throw new HttpException('Terlalu banyak permintaan kode. Coba lagi nanti.', HttpStatus.TOO_MANY_REQUESTS);
    }
    recent.push(now);
    this.ipHits.set(ip, recent);
  }

  /** Kirim OTP ke email calon admin gym. */
  async request(rawEmail: string, ip: string) {
    const email = this.normalize(rawEmail);
    this.throttleIp(ip);
    if (await this.prisma.user.findUnique({ where: { email } })) {
      throw new ConflictException('Email sudah terdaftar. Silakan masuk atau gunakan email lain.');
    }

    const now = new Date();
    const old = await this.prisma.emailVerification.findUnique({ where: { email } });
    const sameWindow = !!old && now.getTime() - old.windowStart.getTime() < 3_600_000;
    if (old) {
      const wait = Math.ceil((RESEND_GAP - (now.getTime() - old.sentAt.getTime())) / 1000);
      if (wait > 0) {
        throw new HttpException(`Tunggu ${wait} detik sebelum meminta kode lagi.`, HttpStatus.TOO_MANY_REQUESTS);
      }
      if (sameWindow && old.sentCount >= MAX_PER_HOUR) {
        throw new HttpException('Terlalu banyak permintaan kode untuk email ini. Coba lagi nanti.', HttpStatus.TOO_MANY_REQUESTS);
      }
    }

    const otp = randomInt(0, 1_000_000).toString().padStart(6, '0');
    const data = {
      otpHash: this.hash(`${email}:${otp}`),
      tokenHash: null,
      expiresAt: new Date(now.getTime() + OTP_TTL),
      attempts: 0,
      sentAt: now,
      sentCount: sameWindow && old ? old.sentCount + 1 : 1,
      windowStart: sameWindow && old ? old.windowStart : now,
    };
    await this.prisma.emailVerification.upsert({
      where: { email },
      create: { email, ...data },
      update: data,
    });

    // di-await: di serverless (Vercel) proses bisa dihentikan setelah respons terkirim
    const mail = otpEmail({ otp, purpose: 'register', minutes: OTP_TTL / 60_000 });
    const sent = await this.mail.send(email, mail.subject, mail.text, mail.html);
    // Production tanpa email terkirim = pendaftar tidak akan pernah menerima kode: beri tahu.
    // (Di pengembangan tanpa SMTP, kode dicetak di log server.)
    if (!sent && process.env.NODE_ENV === 'production') {
      await this.prisma.emailVerification.deleteMany({ where: { email } });
      throw new ServiceUnavailableException('Gagal mengirim email verifikasi. Periksa alamat email atau coba lagi nanti.');
    }
    return {
      message: `Kode verifikasi dikirim ke ${email}.`,
      expiresInSeconds: OTP_TTL / 1000,
      resendAfterSeconds: RESEND_GAP / 1000,
    };
  }

  /** Cocokkan OTP. Bila benar, kembalikan bukti verifikasi sekali pakai. */
  async verify(rawEmail: string, otp: string) {
    const email = this.normalize(rawEmail);
    const live = { email, expiresAt: { gt: new Date() }, otpHash: { not: null } };
    // hitung percobaan secara atomik, maksimal 5 per kode
    const tried = await this.prisma.emailVerification.updateMany({
      where: { ...live, attempts: { lt: MAX_ATTEMPTS } },
      data: { attempts: { increment: 1 } },
    });
    if (!tried.count) throw new BadRequestException(`${INVALID}. Minta kode baru.`);

    const verificationToken = randomBytes(32).toString('hex');
    // OTP langsung dihapus saat cocok, sehingga hanya bisa dipakai sekali
    const used = await this.prisma.emailVerification.updateMany({
      where: { email, otpHash: this.hash(`${email}:${otp}`) },
      data: {
        otpHash: null,
        tokenHash: this.hash(`${email}:${verificationToken}`),
        expiresAt: new Date(Date.now() + TOKEN_TTL),
      },
    });
    if (!used.count) throw new BadRequestException(INVALID);
    return { verificationToken };
  }

  /** Pastikan email ini sudah diverifikasi (bukti masih berlaku). Tidak menghapus bukti. */
  async assertVerified(rawEmail: string, token: string) {
    const email = this.normalize(rawEmail);
    const row = await this.prisma.emailVerification.findFirst({
      where: { email, tokenHash: this.hash(`${email}:${token}`), expiresAt: { gt: new Date() } },
    });
    if (!row) {
      throw new BadRequestException('Verifikasi email belum dilakukan atau sudah kedaluwarsa. Ulangi verifikasi.');
    }
  }

  /** Hapus bukti setelah akun berhasil dibuat (sekali pakai). */
  async consume(rawEmail: string) {
    await this.prisma.emailVerification.deleteMany({ where: { email: this.normalize(rawEmail) } });
  }
}
