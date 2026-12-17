import { Transform, Type } from 'class-transformer';
import { IsEmail, IsInt, IsOptional, IsString, Matches, Max, MaxLength, Min, MinLength } from 'class-validator';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);

/** Body multipart pendaftaran PT (file: photo, ktp, cv, certificate). */
export class CreateTrainerApplicationDto {
  @Transform(trim) @IsString() @MinLength(2) @MaxLength(80)
  name: string;

  @Transform(trim) @IsEmail()
  email: string;

  @Transform(trim) @Matches(/^[0-9+\-\s]{8,16}$/, { message: 'No. HP tidak valid (8-16 digit)' })
  phone: string;

  @IsString() @MinLength(6) @MaxLength(72)
  password: string;

  @Transform(trim) @IsString()
  gymId: string;

  @Transform(trim) @IsString() @MinLength(3) @MaxLength(60)
  specialization: string;

  @Type(() => Number) @IsInt() @Min(0) @Max(60)
  experienceYears: number;

  @IsOptional() @Transform(trim) @IsString() @MaxLength(300)
  bio?: string;

  @Transform(trim) @IsString() @MinLength(2) @MaxLength(100)
  certificateName: string;
}

export class ReviewDto {
  @IsOptional() @Transform(trim) @IsString() @MaxLength(500)
  note?: string;
}
