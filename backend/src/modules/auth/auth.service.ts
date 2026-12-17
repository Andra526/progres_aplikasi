import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { randomBytes } from 'crypto';
import { toPublicUser } from '../../common/utils/serializers';
import { PrismaService } from '../../database/prisma/prisma.service';
import { GoogleLoginDto, LoginDto, RegisterDto } from './dto/auth.dto';
import { GoogleVerifier } from './google-verifier.service';

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
    private readonly google: GoogleVerifier,
  ) {}

  async register(dto: RegisterDto) {
    const email = dto.email.trim().toLowerCase();

    const exists = await this.prisma.user.findUnique({ where: { email } });
    if (exists) throw new ConflictException('Email sudah terdaftar');

    if (dto.role === 'TRAINER') {
      throw new BadRequestException(
        'Pendaftaran Personal Trainer memakai formulir pendaftaran PT (dengan berkas) dan perlu persetujuan Superadmin',
      );
    }

    const passwordHash = await bcrypt.hash(dto.password, 10);
    const user = await this.prisma.user.create({
      data: {
        name: dto.name.trim(),
        email,
        phone: dto.phone,
        passwordHash,
        role: 'MEMBER',
      },
    });

    return this.buildAuthResponse(user.id);
  }

  async login(dto: LoginDto) {
    const identifier = dto.identifier.trim().toLowerCase();
    const user = await this.prisma.user.findFirst({
      where: { OR: [{ email: identifier }, { phone: dto.identifier.trim() }] },
    });
    if (!user || !(await bcrypt.compare(dto.password, user.passwordHash))) {
      throw new UnauthorizedException('Email/No. HP atau password salah');
    }
    return this.buildAuthResponse(user.id);
  }

  /** Masuk / daftar dengan Google. Akun baru selalu MEMBER. */
  async googleLogin(dto: GoogleLoginDto) {
    const g = await this.google.verify(dto);
    if (!g.emailVerified) throw new UnauthorizedException('Email Google belum terverifikasi');

    let user = await this.prisma.user.findUnique({ where: { googleId: g.sub } });
    if (!user) {
      const byEmail = await this.prisma.user.findUnique({ where: { email: g.email } });
      if (byEmail) {
        if (byEmail.role === 'ADMIN' || byEmail.role === 'SUPERADMIN') {
          throw new ForbiddenException('Akun ini masuk memakai email dan password');
        }
        user = await this.prisma.user.update({
          where: { id: byEmail.id },
          data: { googleId: g.sub, photoUrl: byEmail.photoUrl ?? g.picture },
        });
      } else {
        const pending = await this.prisma.trainerApplication.findFirst({
          where: { email: g.email, status: 'PENDING' },
        });
        if (pending) {
          throw new ConflictException(
            `Email ini sedang mendaftar sebagai PT (kode ${pending.code}). Cek statusnya dulu di "Cek Status Pendaftaran PT".`,
          );
        }
        user = await this.prisma.user.create({
          data: {
            name: g.name,
            email: g.email,
            googleId: g.sub,
            photoUrl: g.picture,
            // akun Google tidak punya password; hash acak agar tidak bisa ditebak
            passwordHash: await bcrypt.hash(randomBytes(32).toString('hex'), 10),
            role: 'MEMBER',
          },
        });
      }
    }
    return this.buildAuthResponse(user.id);
  }

  async me(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      include: { trainerProfile: true },
    });
    if (!user) throw new UnauthorizedException('Akun tidak ditemukan');
    return toPublicUser(user);
  }

  private async buildAuthResponse(userId: string) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
      include: { trainerProfile: true },
    });
    const gymId = user.trainerProfile?.gymId ?? user.managedGymId ?? null;
    const accessToken = await this.jwt.signAsync({
      sub: user.id,
      role: user.role,
      gymId,
    });
    return { accessToken, user: toPublicUser(user) };
  }
}
