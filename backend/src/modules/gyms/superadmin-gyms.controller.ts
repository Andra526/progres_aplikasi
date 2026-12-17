import { Body, Controller, Delete, Get, Param, Post } from '@nestjs/common';
import { Roles } from '../../common/decorators/roles.decorator';
import { CreateGymBySuperadminDto } from './dto/create-gym-admin.dto';
import { SuperadminGymsService } from './superadmin-gyms.service';

/** Khusus Superadmin: kelola seluruh cabang gym. */
@Roles('SUPERADMIN')
@Controller('superadmin/gyms')
export class SuperadminGymsController {
  constructor(private readonly service: SuperadminGymsService) {}

  @Get() list() { return this.service.list(); }
  @Post() create(@Body() dto: CreateGymBySuperadminDto) { return this.service.create(dto); }
  @Delete(':id') remove(@Param('id') id: string) { return this.service.remove(id); }
}
