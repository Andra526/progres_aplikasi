import { Body, Controller, Delete, Get, Param, Post } from '@nestjs/common';
import { AuthUser, CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { ChatbotService } from './chatbot.service';
import { ChatDto } from './dto/chat.dto';

@Controller('chatbot')
@Roles('MEMBER', 'TRAINER')
export class ChatbotController {
  constructor(private readonly chatbot: ChatbotService) {}

  /** Tanya GymFit AI. Isi conversationId untuk melanjutkan percakapan. */
  @Post()
  ask(@CurrentUser() user: AuthUser, @Body() dto: ChatDto) {
    return this.chatbot.ask(user.id, dto.message, dto.conversationId, dto.history);
  }

  /** Riwayat: daftar percakapan. */
  @Get('conversations')
  list(@CurrentUser() user: AuthUser) {
    return this.chatbot.listConversations(user.id);
  }

  /** Riwayat: isi satu percakapan. */
  @Get('conversations/:id')
  detail(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.chatbot.getConversation(user.id, id);
  }

  /** Hapus semua riwayat chat milik pengguna. */
  @Delete('conversations')
  clear(@CurrentUser() user: AuthUser) {
    return this.chatbot.clearConversations(user.id);
  }

  /** Hapus satu percakapan. */
  @Delete('conversations/:id')
  remove(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.chatbot.deleteConversation(user.id, id);
  }
}
