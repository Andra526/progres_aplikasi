import { Body, Controller, Post } from '@nestjs/common';
import { AuthUser, CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { ChatbotService } from './chatbot.service';
import { ChatDto } from './dto/chat.dto';

@Controller('chatbot')
@Roles('MEMBER', 'TRAINER')
export class ChatbotController {
  constructor(private readonly chatbot: ChatbotService) {}

  @Post()
  ask(@CurrentUser() user: AuthUser, @Body() dto: ChatDto) {
    return this.chatbot.ask(user.id, dto.message, dto.history);
  }
}
