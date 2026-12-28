import { ConflictException, HttpException, HttpStatus, Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { removeUploaded, saveUploadedFiles } from '../../common/utils/upload';
import { toPublicUser } from '../../common/utils/serializers';
import { PrismaService } from '../../database/prisma/prisma.service';
import { RegisterGymDto } from './dto/register-gym.dto';
import { EmailVerificationService } from './email-verification.service';

const WINDOW_MS = 60 * 60 * 1000;
const MAX_PER_WINDOW = 10;

@Injectable()
export class GymApplicationsService {
  private readonly hits = new Map<string, number[]>();

  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
    private readonly verification: EmailVerificationService,
  ) {}

  /** Pembatas sederhana: maks 10 pendaftaran per IP per jam (tanpa super admin = tanpa persetujuan). */
  private throttle(ip: string) {
    const now = Date.now();
    const recent = (this.hits.get(ip) ?? []).filter((t) => now - t < WINDOW_MS);
    if (recent.length >= MAX_PER_WINDOW) {
      throw new HttpException('Terlalu banyak pendaftaran, coba lagi nanti', HttpStatus.TOO_MANY_REQUESTS);
    }
    recent.push(now);
    this.hits.set(ip, recent);
  }

  /** Membuat cabang gym + akun admin-nya sekaligus (setelah email terverifikasi OTP); langsung tampil di aplikasi HP. */
  async register(dto: RegisterGymDto, files: Express.Multer.File[], ip: string) {
    const urls = await saveUploadedFiles(files);
    try {
      this.throttle(ip);
      const email = dto.email.trim().toLowerCase();
      if (await this.prisma.user.findUnique({ where: { email } })) {
        throw new ConflictException('Email sudah terdaftar');
      }
      const gymName = dto.gymName.trim();
      if (await this.prisma.gym.findUnique({ where: { name: gymName } })) {
        throw new ConflictException('Nama gym sudah dipakai, tambahkan nama cabang/lokasi');
      }
      // Email wajib sudah diverifikasi lewat OTP sebelum akun dibuat.
      await this.verification.assertVerified(email, dto.verificationToken);

      const passwordHash = await bcrypt.hash(dto.password, 10);
      const gym = await this.prisma.gym.create({
        data: {
          name: gymName,
          city: dto.city.trim(),
          address: dto.address.trim(),
          openHours: dto.openHours?.trim() || '06.00 - 22.00',
          phone: dto.phone?.trim() || '',
          imageUrl: urls[0] ?? '',
          images: { create: urls.map((url) => ({ url })) },
        },
      });
      const user = await this.prisma.user.create({
        data: {
          name: dto.ownerName.trim(),
          email,
          phone: dto.phone?.trim(),
          passwordHash,
          role: 'ADMIN',
          managedGymId: gym.id,
          birthPlace: dto.birthPlace.trim(),
          birthDate: new Date(dto.birthDate),
        },
      });
      await this.verification.consume(email); // bukti verifikasi sekali pakai
      const accessToken = await this.jwt.signAsync({ sub: user.id, role: 'ADMIN', gymId: gym.id });
      return { accessToken, user: toPublicUser(user), gym };
    } catch (e) {
      await Promise.all(urls.map((u) => removeUploaded(u))); // jangan tinggalkan file yatim bila gagal
      throw e;
    }
  }
}
