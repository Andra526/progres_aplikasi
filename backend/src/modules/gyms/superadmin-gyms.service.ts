import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import * as bcrypt from 'bcryptjs';
import { removeUploaded } from '../../common/utils/upload';
import { PrismaService } from '../../database/prisma/prisma.service';
import { CreateGymBySuperadminDto } from './dto/create-gym-admin.dto';

/** Kelola seluruh cabang gym oleh Superadmin: daftar, tambah (+ akun admin), hapus. */
@Injectable()
export class SuperadminGymsService {
  constructor(private readonly prisma: PrismaService) {}

  async list() {
    const gyms = await this.prisma.gym.findMany({
      orderBy: { createdAt: 'desc' },
      include: {
        admins: { select: { id: true, name: true, email: true } },
        _count: { select: { trainers: true, memberships: true, plans: true } },
      },
    });
    return gyms.map((g) => ({
      id: g.id,
      name: g.name,
      city: g.city,
      address: g.address,
      openHours: g.openHours,
      phone: g.phone,
      createdAt: g.createdAt,
      admins: g.admins,
      trainerCount: g._count.trainers,
      membershipCount: g._count.memberships,
      planCount: g._count.plans,
    }));
  }

  async create(dto: CreateGymBySuperadminDto) {
    const name = dto.name.trim();
    if (await this.prisma.gym.findUnique({ where: { name } })) {
      throw new ConflictException('Nama gym sudah dipakai, tambahkan nama cabang/lokasi');
    }

    // Akun admin opsional, tetapi bila diisi harus lengkap.
    const adminFields = [dto.adminName, dto.adminEmail, dto.adminPassword];
    const wantsAdmin = adminFields.some((v) => v && v.trim());
    let adminEmail = '';
    if (wantsAdmin) {
      if (adminFields.some((v) => !v || !v.trim())) {
        throw new BadRequestException('Nama, email, dan password admin harus diisi semua (atau kosongkan semuanya)');
      }
      adminEmail = dto.adminEmail!.trim().toLowerCase();
      if (await this.prisma.user.findUnique({ where: { email: adminEmail } })) {
        throw new ConflictException('Email admin sudah terdaftar');
      }
    }

    const passwordHash = wantsAdmin ? await bcrypt.hash(dto.adminPassword!, 10) : '';
    const gym = await this.prisma.$transaction(async (tx) => {
      const created = await tx.gym.create({
        data: {
          name,
          city: dto.city.trim(),
          address: dto.address.trim(),
          openHours: dto.openHours?.trim() || '06.00 - 22.00',
          phone: dto.phone?.trim() || '',
          imageUrl: '',
        },
      });
      if (wantsAdmin) {
        await tx.user.create({
          data: {
            name: dto.adminName!.trim(),
            email: adminEmail,
            phone: dto.phone?.trim() || undefined,
            passwordHash,
            role: 'ADMIN',
            managedGymId: created.id,
          },
        });
      }
      return created;
    });
    return { id: gym.id, name: gym.name, adminCreated: wantsAdmin };
  }

  /** Cabang yang masih punya PT, membership, atau pendaftaran PT tidak boleh dihapus. */
  async remove(id: string) {
    const gym = await this.prisma.gym.findUnique({
      where: { id },
      include: {
        images: { select: { url: true } },
        _count: { select: { trainers: true, memberships: true, trainerApplications: true } },
      },
    });
    if (!gym) throw new NotFoundException('Cabang tidak ditemukan');

    const { trainers, memberships, trainerApplications } = gym._count;
    if (trainers || memberships || trainerApplications) {
      const parts = [
        trainers && `${trainers} PT`,
        memberships && `${memberships} membership`,
        trainerApplications && `${trainerApplications} pendaftaran PT`,
      ].filter(Boolean);
      throw new ConflictException(
        `Cabang masih punya ${parts.join(', ')}. Hapus atau pindahkan dulu sebelum menghapus cabang.`,
      );
    }

    await this.prisma.gym.delete({ where: { id } }); // fasilitas, paket, foto ikut terhapus; admin dilepas dari cabang
    await Promise.all([gym.imageUrl, ...gym.images.map((i) => i.url)].map((u) => removeUploaded(u)));
    return { ok: true };
  }
}
