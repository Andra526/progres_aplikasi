import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Patch,
  Post,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { AuthUser, CurrentUser } from '../../common/decorators/current-user.decorator';
import { imageUploadOptions } from '../../common/utils/upload';
import { UpdateUserDto } from './dto/update-user.dto';
import { UsersService } from './users.service';

@Controller('users')
export class UsersController {
  constructor(private readonly users: UsersService) {}

  @Get('me')
  getMe(@CurrentUser() user: AuthUser) {
    return this.users.getMe(user.id);
  }

  @Patch('me')
  updateMe(@CurrentUser() user: AuthUser, @Body() dto: UpdateUserDto) {
    return this.users.updateMe(user.id, dto);
  }

  /** Ganti / tambah foto profil (multipart, field "photo"; JPG/PNG/WEBP maks 3 MB). */
  @Post('me/photo')
  @UseInterceptors(FileInterceptor('photo', imageUploadOptions))
  uploadPhoto(@CurrentUser() user: AuthUser, @UploadedFile() file?: Express.Multer.File) {
    if (!file) throw new BadRequestException('Pilih foto terlebih dahulu');
    return this.users.setPhoto(user.id, file);
  }

  @Delete('me/photo')
  deletePhoto(@CurrentUser() user: AuthUser) {
    return this.users.removePhoto(user.id);
  }
}
