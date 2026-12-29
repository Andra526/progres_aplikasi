import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsIn,
  IsNotEmpty,
  IsOptional,
  IsString,
  MaxLength,
  ValidateNested,
} from 'class-validator';

export class ChatTurnDto {
  @IsIn(['user', 'assistant'])
  role: 'user' | 'assistant';

  @IsString()
  @MaxLength(2000)
  content: string;
}

export class ChatDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(1000)
  message: string;

  /** Lanjutkan percakapan ini. Kosong = mulai percakapan baru. Konteks dibaca dari riwayat di server. */
  @IsOptional()
  @IsString()
  @MaxLength(40)
  conversationId?: string;

  /** (Kompatibilitas app lama) konteks dari klien; diabaikan bila conversationId diisi. */
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(12)
  @ValidateNested({ each: true })
  @Type(() => ChatTurnDto)
  history?: ChatTurnDto[];
}
