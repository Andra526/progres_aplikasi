/** Isi email OTP (teks polos + HTML bermerek GymFit). */
export type OtpPurpose = 'reset' | 'register';

export function otpEmail(opts: { otp: string; purpose: OtpPurpose; minutes: number }) {
  const { otp, purpose, minutes } = opts;
  const subject =
    purpose === 'reset' ? 'Kode OTP reset password GymFit' : 'Kode verifikasi email GymFit';
  const heading = purpose === 'reset' ? 'Reset password' : 'Verifikasi email';
  const lead =
    purpose === 'reset'
      ? 'Gunakan kode berikut untuk mengatur ulang password akun GymFit Anda.'
      : 'Gunakan kode berikut untuk memverifikasi email dan menyelesaikan pendaftaran gym Anda.';
  const warn = 'Jangan bagikan kode ini kepada siapa pun. Abaikan email ini jika Anda tidak memintanya.';

  const text = `${lead}\n\nKode OTP Anda: ${otp}\nBerlaku ${minutes} menit.\n\n${warn}`;

  const digits = otp
    .split('')
    .map(
      (d) =>
        `<td style="width:44px;height:56px;background:#ffffff;border:2px solid #0d0d0c;border-radius:8px;text-align:center;font:700 28px 'Courier New',monospace;color:#0d0d0c">${d}</td><td style="width:8px"></td>`,
    )
    .join('');

  const html = `<!doctype html>
<html lang="id"><body style="margin:0;padding:24px;background:#f1f0ea;font-family:Arial,Helvetica,sans-serif;color:#0d0d0c">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0"><tr><td align="center">
    <table role="presentation" width="480" cellspacing="0" cellpadding="0" style="max-width:480px;background:#ffffff;border-radius:12px;overflow:hidden">
      <tr><td style="background:#0d0d0c;padding:22px 28px">
        <span style="font-size:22px;font-weight:800;color:#c8f03c;letter-spacing:-.5px">GymFit</span>
      </td></tr>
      <tr><td style="padding:28px">
        <h1 style="margin:0 0 8px;font-size:22px">${heading}</h1>
        <p style="margin:0 0 22px;color:#3a3a37;font-size:14px;line-height:1.5">${lead}</p>
        <table role="presentation" cellspacing="0" cellpadding="0" align="center"><tr>${digits}</tr></table>
        <p style="margin:22px 0 0;text-align:center;font-size:13px;color:#74746e">Berlaku <b>${minutes} menit</b>.</p>
        <p style="margin:22px 0 0;padding-top:16px;border-top:1px solid #dedcd4;font-size:12px;color:#74746e;line-height:1.5">${warn}</p>
      </td></tr>
    </table>
  </td></tr></table>
</body></html>`;

  return { subject, text, html };
}
