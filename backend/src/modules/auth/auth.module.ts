import { Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth.controller';
import { MailModule } from '../mail/mail.module';
import { PasswordResetService } from './password-reset.service';
import { AuthService } from './auth.service';
import { GoogleVerifier } from './google-verifier.service';

@Module({
  imports: [
    MailModule,
    JwtModule.registerAsync({
      global: true,
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        secret: config.get<string>('jwtSecret'),
        signOptions: {
          expiresIn: config.get<string>('jwtExpiresIn') as any,
        },
      }),
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, GoogleVerifier, PasswordResetService],
  exports: [AuthService],
})
export class AuthModule {}
