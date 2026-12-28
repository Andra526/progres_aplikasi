import { useState, type FormEvent } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import toast from 'react-hot-toast';
import { api } from '../api';
import { Field, Logo } from '../components/ui';
import { OtpInput, Stepper, SuccessCheck, passwordStrength } from '../components/otp';
import { clock, useCountdown } from '../hooks';

const OTP_SECONDS = 300; // OTP berlaku 5 menit (sama dengan aplikasi HP)
const RESEND_SECONDS = 60;
const STEPS = ['Email', 'Kode OTP', 'Password baru', 'Selesai'];

/** Lupa password admin gym: email -> OTP 6 digit -> password baru -> selesai. */
export default function ForgotPassword() {
  const nav = useNavigate();
  const [step, setStep] = useState(0);
  const [email, setEmail] = useState('');
  const [otp, setOtp] = useState('');
  const [otpStatus, setOtpStatus] = useState<'idle' | 'error' | 'ok'>('idle');
  const [otpMsg, setOtpMsg] = useState('');
  const [shakeKey, setShakeKey] = useState(0);
  const [resetToken, setResetToken] = useState('');
  const [pw, setPw] = useState('');
  const [pw2, setPw2] = useState('');
  const [show, setShow] = useState(false);
  const [busy, setBusy] = useState(false);
  const resend = useCountdown();
  const expiry = useCountdown();

  const cleanEmail = email.trim();
  const strength = passwordStrength(pw);
  const match = pw2.length > 0 && pw === pw2;

  const sendCode = async (again: boolean) => {
    setBusy(true);
    try {
      await api.post('/auth/forgot-password', { email: cleanEmail });
      resend.start(RESEND_SECONDS);
      expiry.start(OTP_SECONDS);
      setOtp('');
      setOtpStatus('idle');
      setOtpMsg('');
      if (again) toast.success('Kode baru dikirim. Cek inbox dan folder spam.');
      else setStep(1);
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setBusy(false);
    }
  };

  const onEmail = (e: FormEvent) => {
    e.preventDefault();
    void sendCode(false);
  };

  const verify = async (code: string) => {
    if (busy || otpStatus === 'ok') return;
    setBusy(true);
    try {
      const r = await api.post<{ resetToken: string }>('/auth/verify-otp', { email: cleanEmail, otp: code });
      setResetToken(r.resetToken);
      setOtpStatus('ok');
      setOtpMsg('');
      window.setTimeout(() => setStep(2), 1000);
    } catch (e) {
      setOtpStatus('error');
      setOtpMsg((e as Error).message);
      setShakeKey((k) => k + 1);
      window.setTimeout(() => { setOtp(''); setOtpStatus('idle'); }, 650);
    } finally {
      setBusy(false);
    }
  };

  const savePassword = async (e: FormEvent) => {
    e.preventDefault();
    if (pw.length < 6) return void toast.error('Password minimal 6 karakter');
    if (pw !== pw2) return void toast.error('Konfirmasi password tidak sama');
    setBusy(true);
    try {
      await api.post('/auth/reset-password', { resetToken, password: pw });
      setStep(3);
    } catch (err) {
      const msg = (err as Error).message;
      toast.error(msg);
      // Sesi reset habis: ulangi dari awal.
      if (/sesi reset/i.test(msg)) { setStep(0); setOtp(''); setOtpStatus('idle'); }
    } finally {
      setBusy(false);
    }
  };

  const expired = step === 1 && expiry.left === 0;

  return (
    <div className="auth-page">
      <div className="auth-side">
        <Link to="/"><Logo light /></Link>
        <h2>Lupa password? Pulihkan akses dalam semenit.</h2>
        <ul className="ticks">
          <li>Kode OTP 6 digit dikirim ke email admin gym</li>
          <li>Kode berlaku 5 menit dan hanya bisa dipakai sekali</li>
          <li>Password lama langsung tergantikan setelah selesai</li>
        </ul>
      </div>

      <div className="auth-card">
        <Stepper labels={STEPS} current={step} />

        <div className="step-in stagger" key={step}>
          {step === 0 && (
            <form className="stack" onSubmit={onEmail}>
              <h1>Lupa password</h1>
              <p className="muted">Masukkan email yang terdaftar di gym Anda. Kami kirim kode OTP 6 digit ke email itu.</p>
              <Field label="Email admin gym">
                <input type="email" required autoFocus value={email} onChange={(e) => setEmail(e.target.value)} placeholder="nama@email.com" />
              </Field>
              <button className="btn btn-dark btn-block btn-shine" disabled={busy || !cleanEmail}>
                {busy ? 'Mengirim kode…' : 'Kirim Kode OTP'}
              </button>
              <p className="muted center"><Link to="/masuk">← Kembali ke login</Link></p>
            </form>
          )}

          {step === 1 && (
            <div className="stack">
              <h1>Verifikasi OTP</h1>
              <p className="muted">
                Jika email terdaftar, kode 6 digit dikirim ke <b className="mail-chip">{cleanEmail}</b>.{' '}
                <button type="button" className="link-btn inline" onClick={() => { setStep(0); setOtp(''); setOtpStatus('idle'); }}>Ganti email</button>
              </p>
              <OtpInput
                value={otp}
                onChange={(v) => { setOtp(v); if (otpMsg) setOtpMsg(''); }}
                onComplete={verify}
                status={otpStatus}
                shakeKey={shakeKey}
                disabled={busy && otpStatus !== 'idle'}
                autoFocus
              />
              <p className={`otp-msg${otpMsg || expired || (expiry.left > 0 && expiry.left <= 60) ? ' warn' : ''}`} aria-live="polite">
                {otpStatus === 'ok' ? '✓ Kode benar' : otpMsg || (expired ? 'Kode kedaluwarsa. Kirim ulang kode baru.' : `Kode berlaku ${clock(expiry.left)}`)}
              </p>
              <button className="btn btn-dark btn-block btn-shine" disabled={busy || otp.length !== 6 || otpStatus === 'ok'} onClick={() => void verify(otp)}>
                {busy ? 'Memeriksa…' : 'Verifikasi'}
              </button>
              <button type="button" className="link-btn" disabled={resend.left > 0 || busy} onClick={() => void sendCode(true)}>
                {resend.left > 0 ? `Kirim ulang kode (${resend.left}s)` : 'Kirim ulang kode'}
              </button>
              <p className="muted center small">Tidak menerima email? Cek folder spam atau promosi.</p>
            </div>
          )}

          {step === 2 && (
            <form className="stack" onSubmit={savePassword}>
              <h1>Password baru</h1>
              <p className="muted">Buat password baru untuk <b className="mail-chip">{cleanEmail}</b>.</p>
              <Field label="Password baru" hint="Minimal 6 karakter">
                <div className="pw">
                  <input type={show ? 'text' : 'password'} required minLength={6} maxLength={72} autoFocus value={pw} onChange={(e) => setPw(e.target.value)} autoComplete="new-password" />
                  <button type="button" className="pw-toggle" onClick={() => setShow(!show)} aria-pressed={show}>{show ? 'Sembunyikan' : 'Tampilkan'}</button>
                </div>
              </Field>
              <div className={`meter lv${strength.level}`} aria-hidden><i /><i /><i /><i /></div>
              <p className="muted small meter-label">{strength.label && `Kekuatan: ${strength.label}`}</p>
              <Field label="Ulangi password">
                <input type={show ? 'text' : 'password'} required value={pw2} onChange={(e) => setPw2(e.target.value)} autoComplete="new-password" />
              </Field>
              <p className={`match${pw2 ? (match ? ' ok' : ' no') : ''}`} aria-live="polite">
                {pw2 ? (match ? '✓ Password cocok' : 'Password belum sama') : ''}
              </p>
              <button className="btn btn-dark btn-block btn-shine" disabled={busy || pw.length < 6 || !match}>
                {busy ? 'Menyimpan…' : 'Simpan Password'}
              </button>
            </form>
          )}

          {step === 3 && (
            <div className="stack done">
              <SuccessCheck />
              <h1 className="center">Password diperbarui</h1>
              <p className="muted center">Semuanya beres. Masuk lagi dengan password barumu.</p>
              <button className="btn btn-dark btn-block btn-shine" onClick={() => nav('/masuk', { state: { email: cleanEmail } })}>
                Masuk Sekarang
              </button>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
