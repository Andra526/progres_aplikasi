import { Injectable, NotFoundException } from '@nestjs/common';
import { removeUploaded, saveUploadedFiles } from '../../common/utils/upload';
import { toPublicUser } from '../../common/utils/serializers';
import { PrismaService } from '../../database/prisma/prisma.service';
import { UpdateUserDto } from './dto/update-user.dto';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async getMe(id: string) {
    const user = await this.prisma.user.findUnique({
      where: { id },
      include: { trainerProfile: true },
    });
    if (!user) throw new NotFoundException('User tidak ditemukan');
    return toPublicUser(user);
  }

  async updateMe(id: string, dto: UpdateUserDto) {
    const user = await this.prisma.user.update({
      where: { id },
      data: dto,
      include: { trainerProfile: true },
    });
    return toPublicUser(user);
  }

  async setPhoto(id: string, file: Express.Multer.File) {
    const old = await this.prisma.user.findUnique({ where: { id }, select: { photoUrl: true } });
    if (!old) throw new NotFoundException('User tidak ditemukan');
    const [photoUrl] = await saveUploadedFiles([file]);
    const user = await this.prisma.user.update({
      where: { id },
      data: { photoUrl },
      include: { trainerProfile: true },
    });
    await removeUploaded(old.photoUrl);
    return toPublicUser(user);
  }

  async removePhoto(id: string) {
    const old = await this.prisma.user.findUnique({ where: { id }, select: { photoUrl: true } });
    if (!old) throw new NotFoundException('User tidak ditemukan');
    const user = await this.prisma.user.update({
      where: { id },
      data: { photoUrl: null },
      include: { trainerProfile: true },
    });
    await removeUploaded(old.photoUrl);
    return toPublicUser(user);
  }
}
