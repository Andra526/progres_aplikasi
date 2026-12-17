import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
  Res,
  UploadedFiles,
  UseInterceptors,
} from '@nestjs/common';
import { FileFieldsInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { AuthUser, CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public } from '../../common/decorators/public.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { applicationUploadOptions } from '../../common/utils/upload';
import { CreateTrainerApplicationDto, ReviewDto } from './dto/trainer-application.dto';
import { TrainerApplicationsService, UploadedSet } from './trainer-applications.service';

/** Publik: pendaftar PT mengirim berkas dan mengecek status. */
@Controller('trainer-applications')
export class TrainerApplicationsController {
  constructor(private readonly service: TrainerApplicationsService) {}

  @Public()
  @Post()
  @UseInterceptors(
    FileFieldsInterceptor(
      [
        { name: 'photo', maxCount: 1 },
        { name: 'ktp', maxCount: 1 },
        { name: 'cv', maxCount: 1 },
        { name: 'certificate', maxCount: 1 },
      ],
      applicationUploadOptions,
    ),
  )
  register(
    @Body() dto: CreateTrainerApplicationDto,
    @UploadedFiles() files: UploadedSet,
    @Req() req: { ip?: string },
  ) {
    return this.service.register(dto, files ?? {}, req.ip ?? 'unknown');
  }

  @Public()
  @Get('status')
  status(@Query('email') email: string, @Query('code') code: string, @Req() req: { ip?: string }) {
    return this.service.status(email, code, req.ip ?? 'unknown');
  }
}

/** Khusus Superadmin: tinjau, buka berkas, terima/tolak. */
@Roles('SUPERADMIN')
@Controller('superadmin')
export class SuperadminController {
  constructor(private readonly service: TrainerApplicationsService) {}

  @Get('stats')
  stats() {
    return this.service.stats();
  }

  @Get('trainer-applications')
  list(@Query('status') status?: string, @Query('q') q?: string) {
    return this.service.list(status, q);
  }

  @Get('trainer-applications/:id')
  get(@Param('id') id: string) {
    return this.service.get(id);
  }

  @Get('trainer-applications/:id/files/:kind')
  async file(@Param('id') id: string, @Param('kind') kind: string, @Res() res: Response) {
    const f = await this.service.file(id, kind);
    res.setHeader('Content-Type', f.mime);
    res.setHeader('Content-Disposition', 'inline');
    res.setHeader('Cache-Control', 'private, no-store');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.sendFile(f.path);
  }

  @Patch('trainer-applications/:id/approve')
  approve(@Param('id') id: string, @Body() dto: ReviewDto, @CurrentUser() user: AuthUser) {
    return this.service.approve(id, user.id, dto.note);
  }

  @Patch('trainer-applications/:id/reject')
  reject(@Param('id') id: string, @Body() dto: ReviewDto, @CurrentUser() user: AuthUser) {
    return this.service.reject(id, user.id, dto.note);
  }
}
