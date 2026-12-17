import {
  BadRequestException,
  ConflictException,
  HttpException,
  HttpStatus,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import * as bcrypt from 'bcryptjs';
import { randomBytes } from 'crypto';
import {
  privateFilePath,
  privateMimeType,
  publishPrivateImage,
  removePrivate,
} from '../../common/utils/upload';
import { PrismaService } from '../../database/prisma/prisma.service';
import { MailService } from '../mail/mail.service';
import { CreateTrainerApplicationDto } from './dto/trainer-application.dto';

export type ApplicationStatus = 'PENDING' | 'APPROVED' | 'REJECTED';
export const FILE_KINDS = ['photo', 'ktp', 'cv', 'certificate'] as const;
export type FileKind = (typeof FILE_KINDS)[number];
export type UploadedSet = Partial<Record<FileKind, Express.Multer.File[]>>;

const HOUR = 60 * 60 * 1000;
const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // tanpa 0/O/1/I agar mudah dibaca

const FILE_COLUMN: Record<FileKind, 'photoFile' | 'ktpFile' | 'cvFile' | 'certificateFile'> = {
  photo: 'photoFile',
  ktp: 'ktpFile',
  cv: 'cvFile',
  certificate: 'certificateFile',
};
const FILE_LABEL: Record<FileKind, string> = {
  photo: 'Foto',
  ktp: 'KTP',
  cv: 'CV',
  certificate: 'Sertifikat',
};

@Injectable()
export class TrainerApplicationsService {
  private readonly hits = new Map<string, number[]>();

  constructor(
    private readonly prisma: PrismaService,
    private readonly mail: MailService,
  ) {}

  /** Pembatas sederhana per IP (anti spam / tebak kode). */
  private throttle(bucket: string, ip: string, max: number) {
    const key = `${bucket}:${ip}`;
    const now = Date.now();
    const recent = (this.hits.get(key) ?? []).filter((t) => now - t < HOUR);
    if (recent.length >= max) {
      throw new HttpException('Terlalu banyak percobaan, coba lagi nanti', HttpStatus.TOO_MANY_REQUESTS);
    }
    recent.push(now);
    this.hits.set(key, recent);
  }

  private newCode() {
    const bytes = randomBytes(6);
    return 'PT-' + Array.from(bytes, (b) => CODE_CHARS[b % CODE_CHARS.length]).join('');
  }

  // ------------------------------------------------------------ pendaftar (publik)

  async register(dto: CreateTrainerApplicationDto, files: UploadedSet, ip: string) {
    const saved = FILE_KINDS.map((k) => files[k]?.[0]?.filename).filter(Boolean) as string[];
    try {
      this.throttle('register', ip, 5);
      const missing = FILE_KINDS.filter((k) => !files[k]?.[0]);
      if (missing.length) {
        throw new BadRequestException(`Berkas wajib diunggah: ${missing.map((k) => FILE_LABEL[k]).join(', ')}`);
      }

      const email = dto.email.toLowerCase();
      if (await this.prisma.user.findUnique({ where: { email } })) {
        throw new ConflictException('Email sudah terdaftar sebagai akun. Silakan login.');
      }
      const pending = await this.prisma.trainerApplication.findFirst({
        where: { email, status: 'PENDING' },
      });
      if (pending) {
        throw new ConflictException(
          `Pendaftaran dengan email ini masih ditinjau (kode ${pending.code}). Cek statusnya di halaman status pendaftaran.`,
        );
      }
      const gym = await this.prisma.gym.findUnique({ where: { id: dto.gymId } });
      if (!gym) throw new BadRequestException('Cabang gym tidak ditemukan');

      const passwordHash = await bcrypt.hash(dto.password, 10);
      let code = this.newCode();
      while (await this.prisma.trainerApplication.findUnique({ where: { code } })) code = this.newCode();

      const app = await this.prisma.trainerApplication.create({
        data: {
          code,
          name: dto.name,
          email,
          phone: dto.phone,
          passwordHash,
          gymId: gym.id,
          specialization: dto.specialization,
          experienceYears: dto.experienceYears,
          bio: dto.bio ?? '',
          certificateName: dto.certificateName,
          photoFile: files.photo![0].filename,
          ktpFile: files.ktp![0].filename,
          cvFile: files.cv![0].filename,
          certificateFile: files.certificate![0].filename,
        },
      });

      void this.mail.send(
        email,
        'Pendaftaran Personal Trainer GymFit diterima',
        `Halo ${app.name},\n\nTerima kasih sudah mendaftar sebagai Personal Trainer di ${gym.name}.\n` +
          `Data dan berkas Anda sedang ditinjau oleh Superadmin.\n\n` +
          `Kode pendaftaran: ${app.code}\n` +
          `Cek status kapan saja di aplikasi GymFit (menu "Cek Status Pendaftaran PT") memakai email ini dan kode di atas.\n\n` +
          `Kami akan mengirim email lagi setelah ada keputusan.\n\nTim GymFit`,
      );

      return {
        code: app.code,
        status: app.status,
        message: 'Pendaftaran berhasil dikirim dan sedang ditinjau Superadmin.',
      };
    } catch (e) {
      saved.forEach(removePrivate); // jangan tinggalkan berkas yatim bila gagal
      throw e;
    }
  }

  /** Cek status tanpa login: wajib email + kode pendaftaran. */
  async status(email: string, code: string, ip: string) {
    this.throttle('status', ip, 40);
    const app = await this.prisma.trainerApplication.findUnique({
      where: { code: (code ?? '').trim().toUpperCase() },
      include: { gym: { select: { name: true } } },
    });
    if (!app || app.email !== (email ?? '').trim().toLowerCase()) {
      throw new NotFoundException('Pendaftaran tidak ditemukan. Periksa email dan kode pendaftaran.');
    }
    return {
      code: app.code,
      status: app.status,
      name: app.name,
      email: app.email,
      gymName: app.gym.name,
      specialization: app.specialization,
      createdAt: app.createdAt,
      reviewedAt: app.reviewedAt,
      reviewNote: app.status === 'PENDING' ? '' : app.reviewNote,
    };
  }

  // ------------------------------------------------------------------ superadmin

  private toView<T extends { passwordHash?: string }>(app: T) {
    const { passwordHash: _omit, ...rest } = app;
    return rest;
  }

  async stats() {
    const [byStatus, gyms, trainers, members, recent] = await Promise.all([
      this.prisma.trainerApplication.groupBy({ by: ['status'], _count: { _all: true } }),
      this.prisma.gym.count(),
      this.prisma.trainerProfile.count(),
      this.prisma.user.count({ where: { role: 'MEMBER' } }),
      this.prisma.trainerApplication.findMany({
        where: { status: 'PENDING' },
        orderBy: { createdAt: 'asc' },
        take: 5,
        include: { gym: { select: { name: true } } },
      }),
    ]);
    const count = (s: ApplicationStatus) => byStatus.find((b) => b.status === s)?._count._all ?? 0;
    return {
      applications: {
        pending: count('PENDING'),
        approved: count('APPROVED'),
        rejected: count('REJECTED'),
        total: byStatus.reduce((a, b) => a + b._count._all, 0),
      },
      gyms,
      trainers,
      members,
      oldestPending: recent.map((r) => this.toView(r)),
    };
  }

  async list(status?: string, q?: string) {
    const where: Record<string, unknown> = {};
    if (status && ['PENDING', 'APPROVED', 'REJECTED'].includes(status)) where.status = status;
    if (q?.trim()) {
      const term = q.trim();
      where.OR = [
        { name: { contains: term, mode: 'insensitive' } },
        { email: { contains: term, mode: 'insensitive' } },
        { code: { contains: term.toUpperCase() } },
      ];
    }
    const rows = await this.prisma.trainerApplication.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      include: { gym: { select: { id: true, name: true, city: true } } },
    });
    return rows.map((r) => this.toView(r));
  }

  async get(id: string) {
    const app = await this.prisma.trainerApplication.findUnique({
      where: { id },
      include: { gym: { select: { id: true, name: true, city: true } } },
    });
    if (!app) throw new NotFoundException('Pendaftaran tidak ditemukan');
    return this.toView(app);
  }

  /** Path + tipe berkas untuk dikirim ke Superadmin. */
  async file(id: string, kind: string) {
    if (!(FILE_KINDS as readonly string[]).includes(kind)) throw new NotFoundException('Berkas tidak ditemukan');
    const app = await this.prisma.trainerApplication.findUnique({ where: { id } });
    if (!app) throw new NotFoundException('Pendaftaran tidak ditemukan');
    const name = app[FILE_COLUMN[kind as FileKind]];
    const path = privateFilePath(name);
    if (!path) throw new NotFoundException('Berkas tidak ditemukan di server');
    return { path, mime: privateMimeType(name), name };
  }

  async approve(id: string, reviewerId: string, note?: string) {
    const app = await this.prisma.trainerApplication.findUnique({
      where: { id },
      include: { gym: { select: { name: true } } },
    });
    if (!app) throw new NotFoundException('Pendaftaran tidak ditemukan');
    if (app.status !== 'PENDING') throw new ConflictException('Pendaftaran ini sudah diputuskan');
    if (await this.prisma.user.findUnique({ where: { email: app.email } })) {
      throw new ConflictException('Email pendaftar sudah dipakai akun lain, tidak bisa disetujui');
    }

    const photoUrl = await publishPrivateImage(app.photoFile);

    const user = await this.prisma.$transaction(async (tx) => {
      // updateMany + syarat status = cegah dua Superadmin menyetujui bersamaan
      const claimed = await tx.trainerApplication.updateMany({
        where: { id, status: 'PENDING' },
        data: { status: 'APPROVED', reviewedById: reviewerId, reviewedAt: new Date(), reviewNote: note?.trim() ?? '' },
      });
      if (claimed.count === 0) throw new ConflictException('Pendaftaran ini sudah diputuskan');
      const created = await tx.user.create({
        data: {
          name: app.name,
          email: app.email,
          phone: app.phone,
          passwordHash: app.passwordHash,
          role: 'TRAINER',
          photoUrl,
          trainerProfile: {
            create: {
              gymId: app.gymId,
              specialization: app.specialization,
              experienceYears: app.experienceYears,
              bio: app.bio,
            },
          },
        },
      });
      await tx.trainerApplication.update({ where: { id }, data: { createdUserId: created.id } });
      return created;
    });

    void this.mail.send(
      app.email,
      'Pendaftaran Personal Trainer GymFit DITERIMA',
      `Halo ${app.name},\n\nSelamat! Pendaftaran Anda sebagai Personal Trainer di ${app.gym.name} telah DISETUJUI.\n\n` +
        `Akun Anda sudah aktif. Silakan login di aplikasi GymFit memakai email ${app.email} dan password yang Anda buat saat mendaftar.\n` +
        (note?.trim() ? `\nCatatan Superadmin: ${note.trim()}\n` : '') +
        `\nTim GymFit`,
    );
    return { id, status: 'APPROVED', userId: user.id };
  }

  async reject(id: string, reviewerId: string, note?: string) {
    const reason = note?.trim() ?? '';
    if (reason.length < 5) throw new BadRequestException('Tulis alasan penolakan (minimal 5 karakter)');
    const app = await this.prisma.trainerApplication.findUnique({
      where: { id },
      include: { gym: { select: { name: true } } },
    });
    if (!app) throw new NotFoundException('Pendaftaran tidak ditemukan');
    const claimed = await this.prisma.trainerApplication.updateMany({
      where: { id, status: 'PENDING' },
      data: { status: 'REJECTED', reviewedById: reviewerId, reviewedAt: new Date(), reviewNote: reason },
    });
    if (claimed.count === 0) throw new ConflictException('Pendaftaran ini sudah diputuskan');

    void this.mail.send(
      app.email,
      'Pendaftaran Personal Trainer GymFit belum dapat disetujui',
      `Halo ${app.name},\n\nMohon maaf, pendaftaran Anda sebagai Personal Trainer di ${app.gym.name} belum dapat disetujui.\n\n` +
        `Alasan: ${reason}\n\nAnda dapat mendaftar ulang dengan data/berkas yang sudah diperbaiki.\n\nTim GymFit`,
    );
    return { id, status: 'REJECTED' };
  }
}
