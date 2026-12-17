import { IsOptional, IsString, Matches, MinLength } from 'class-validator';

export class UpdateUserDto {
  @IsOptional()
  @IsString()
  @MinLength(2)
  name?: string;

  @IsOptional()
  @IsString()
  @Matches(/^[0-9+\-\s]{8,16}$/, { message: 'No. HP tidak valid (8-16 digit)' })
  phone?: string;

  @IsOptional()
  @IsString()
  photoUrl?: string;
}
