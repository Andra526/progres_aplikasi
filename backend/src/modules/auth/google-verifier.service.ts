import { Injectable, ServiceUnavailableException, UnauthorizedException } from '@nestjs/common';
import { OAuth2Client } from 'google-auth-library';

export interface GoogleProfile {
  sub: string;
  email: string;
  emailVerified: boolean;
  name: string;
  picture?: string;
}

/**
 * Memverifikasi token Google ke server Google (tidak pernah percaya data dari klien).
 * - idToken     : dari Android/iOS (google_sign_in + serverClientId)
 * - accessToken : dari Flutter web (Chrome), dicek lewat tokeninfo + userinfo
 * GOOGLE_CLIENT_ID boleh berisi beberapa Client ID dipisah koma.
 */
@Injectable()
export class GoogleVerifier {
  private clientIds(): string[] {
    return (process.env.GOOGLE_CLIENT_ID ?? '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
  }

  async verify(input: { idToken?: string; accessToken?: string }): Promise<GoogleProfile> {
    const ids = this.clientIds();
    if (ids.length === 0) {
      throw new ServiceUnavailableException('Login Google belum dikonfigurasi di server (GOOGLE_CLIENT_ID)');
    }
    try {
      if (input.idToken) {
        const ticket = await new OAuth2Client().verifyIdToken({ idToken: input.idToken, audience: ids });
        const p = ticket.getPayload();
        if (!p?.sub || !p.email) throw new Error('payload kosong');
        return {
          sub: p.sub,
          email: p.email.toLowerCase(),
          emailVerified: p.email_verified === true,
          name: p.name ?? p.email.split('@')[0],
          picture: p.picture,
        };
      }
      if (input.accessToken) {
        const info = await fetch(
          `https://oauth2.googleapis.com/tokeninfo?access_token=${encodeURIComponent(input.accessToken)}`,
        );
        if (!info.ok) throw new Error('tokeninfo ditolak');
        const t = (await info.json()) as { aud?: string; azp?: string };
        if (!ids.includes(t.aud ?? '') && !ids.includes(t.azp ?? '')) throw new Error('aud tidak cocok');
        const res = await fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
          headers: { Authorization: `Bearer ${input.accessToken}` },
        });
        if (!res.ok) throw new Error('userinfo ditolak');
        const u = (await res.json()) as {
          sub?: string; email?: string; email_verified?: boolean | string; name?: string; picture?: string;
        };
        if (!u.sub || !u.email) throw new Error('profil kosong');
        return {
          sub: u.sub,
          email: u.email.toLowerCase(),
          emailVerified: u.email_verified === true || u.email_verified === 'true',
          name: u.name ?? u.email.split('@')[0],
          picture: u.picture,
        };
      }
    } catch {
      throw new UnauthorizedException('Token Google tidak valid');
    }
    throw new UnauthorizedException('Token Google tidak ada');
  }
}
