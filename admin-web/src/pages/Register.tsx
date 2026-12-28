import { useEffect, useMemo, useRef, useState, type ChangeEvent, type FormEvent } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import toast from 'react-hot-toast';
import { api } from '../api';
import { useAuth } from '../auth';
import { Field, Logo } from '../components/ui';
import { OtpInput, Stepper, SuccessCheck } from '../components/otp';
import { clock, useCountdown } from '../hooks';
import type { Gym, User } from '../types';

const STEPS = ['Data gym', 'Verifikasi email', 'Selesai'];
const OTP_SECONDS = 600; // OTP pendaftaran berlaku 10 menit
const RESEND_SECONDS = 60;
const MAX_FILES = 6;
const MAX_MB = 3;

export default function Register() {
  const { adopt } = useAuth();
  const nav = useNavigate();
  const [busy, setBusy] = useState(false);
  const [stage, setStage] = useState<'form' | 'otp' | 'done'>('form');
  const [otp, setOtp] = useState('');
  const [otpStatus, setOtpStatus] = useState<'idle' | 'error' | 'ok'>('idle');
  const [otpMsg, setOtpMsg] = useState('');
  const [shakeKey, setShakeKey] = useState(0);
  // Bukti email terverifikasi (berlaku 30 menit). Dipakai ulang bila pendaftaran gagal karena data lain.
  const [verified, setVerified] = useState<{ email: string; token: string } | null>(null);
  const [created, setCreated] = useState<{ accessToken: string; user: User; gym: Gym } | null>(null);
  const resend = useCountdown();
  const expiry = useCountdown();
  const finished = useRef(false);
  const [f, setF] = useState({
    ownerName: '', birthPlace: '', birthDate: '', email: '', phone: '', password: '', confirm: '',
    gymName: '', city: '', address: '', openHours: '06.00 - 22.00',
  });
  const [files, setFiles] = useState<File[]>([]);
  const previews = useMemo(() => files.map((x) => URL.createObjectURL(x)), [files]);
  useEffect(() => () => previews.forEach(URL.revokeObjectURL), [previews]);

  const set = (k: keyof typeof f) => (e: ChangeEvent<HTMLInputElement>) => setF({ ...f, [k]: e.target.value });

  const pick = (e: ChangeEvent<HTMLInputElement>) => {
    const chosen = Array.from(e.target.files ?? []);
    e.target.value = '';
    const ok: File[] = [];
    for (const x of chosen) {
      if (!['image/jpeg', 'image/png', 'image/webp'].includes(x.type)) {
        toast.error(`${x.name}: harus JPG, PNG, atau WEBP`);
      } else if (x.size > MAX_MB * 1024 * 1024) {
        toast.error(`${x.name}: lebih dari ${MAX_MB} MB`);
      } else ok.push(x);
    }
    const merged = [...files, ...ok];
    if (merged.length > MAX_FILES) toast(`Maksimal ${MAX_FILES} foto`, { icon: '📷' });
    setFiles(merged.slice(0, MAX_FILES));
  };

  const email = f.email.trim().toLowerCase();

  /** Kirim OTP ke email pendaftar. */
  const sendCode = async (again: boolean) => {
    setBusy(true);
    try {
      await api.post('/gym-applications/send-otp', { email });
      resend.start(RESEND_SECONDS);
      expiry.start(OTP_SECONDS);
      setOtp('');
      setOtpStatus('idle');
      setOtpMsg('');
      if (again) toast.success('Kode baru dikirim. Cek inbox dan folder spam.');
      else setStage('otp');
    } catch (err) {
      toast.error((err as Error).message);
    } finally {
      setBusy(false);
    }
  };

  /** Buat gym + akun admin. Hanya berhasil bila email sudah terverifikasi. */
  const register = async (token: string) => {
    const fd = new FormData();
    (['ownerName', 'birthPlace', 'birthDate', 'phone', 'password', 'gymName', 'city', 'address', 'openHours'] as const)
      .forEach((k) => f[k] && fd.append(k, f[k]));
    fd.append('email', f.email.trim());
    fd.append('verificationToken', token);
    files.forEach((x) => fd.append('images', x));

    setBusy(true);
    try {
      const res = await api.post<{ accessToken: string; user: User; gym: Gym }>('/gym-applications', fd);
      setCreated(res);
      setStage('done');
    } catch (err) {
      const msg = (err as Error).message;
      toast.error(msg);
      if (/verifikasi email/i.test(msg)) setVerified(null); // bukti kedaluwarsa: verifikasi ulang
      setStage('form');
    } finally {
      setBusy(false);
    }
  };

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (f.password !== f.confirm) return void toast.error('Konfirmasi password tidak sama');
    if (new Date(f.birthDate) > new Date()) return void toast.error('Tanggal lahir tidak valid');
    // Email sudah terverifikasi (mis. gagal karena nama gym kembar): langsung daftar, tanpa OTP lagi.
    if (verified && verified.email === email) return void register(verified.token);
    await sendCode(false);
  };

  const verify = async (code: string) => {
    if (busy || otpStatus === 'ok') return;
    setBusy(true);
    let token = '';
    try {
      const r = await api.post<{ verificationToken: string }>('/gym-applications/verify-otp', { email, otp: code });
      token = r.verificationToken;
      setVerified({ email, token });
      setOtpStatus('ok');
      setOtpMsg('');
    } catch (err) {
      setOtpStatus('error');
      setOtpMsg((err as Error).message);
      setShakeKey((k) => k + 1);
      window.setTimeout(() => { setOtp(''); setOtpStatus('idle'); }, 650);
      setBusy(false);
      return;
    }
    await new Promise((r) => window.setTimeout(r, 900)); // beri waktu efek sukses
    await register(token);
  };

  /** Masuk ke dashboard (otomatis setelah beberapa detik, atau lewat tombol). */
  const finish = () => {
    if (finished.current || !created) return;
    finished.current = true;
    adopt(created);
    toast('Cabang Anda sudah tampil di aplikasi GymFit. Lengkapi paket harga agar member bisa berlangganan.', {
      icon: '📱', duration: 6000,
    });
    nav('/admin');
  };

  useEffect(() => {
    if (stage !== 'done') return;
    const id = window.setTimeout(finish, 3200);
    return () => window.clearTimeout(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [stage, created]);

  const expired = stage === 'otp' && expiry.left === 0;
  const stepIndex = stage === 'form' ? 0 : stage === 'otp' ? 1 : 2;

  return (
    <div className="auth-page">
      <div className="auth-side">
        <Link to="/"><Logo light /></Link>
        <h2>Daftarkan gym Anda, tampil di HP member hari ini juga.</h2>
        <ul className="ticks">
          <li>Email diverifikasi dengan kode OTP 6 digit</li>
          <li>Tanpa antre persetujuan — langsung aktif</li>
          <li>Akun admin dibuat otomatis untuk cabang ini</li>
          <li>Tambah PT, paket harga, dan foto kapan saja</li>
        </ul>
      </div>
      {stage === 'form' && (
      <form className="auth-card wide" onSubmit={submit}>
        <Stepper labels={STEPS} current={stepIndex} />
        <h1>Daftarkan Gym</h1>
        <p className="muted">Satu pendaftaran = satu cabang. Untuk cabang lain, daftar lagi dengan email berbeda.</p>

        <h4 className="form-section">Data pemilik</h4>
        <Field label="Nama lengkap"><input required minLength={2} value={f.ownerName} onChange={set('ownerName')} placeholder="Rina Pemilik" /></Field>
        <div className="grid2">
          <Field label="Tempat lahir"><input required minLength={2} value={f.birthPlace} onChange={set('birthPlace')} placeholder="Surabaya" /></Field>
          <Field label="Tanggal lahir"><input type="date" required value={f.birthDate} onChange={set('birthDate')} max={new Date().toISOString().slice(0, 10)} /></Field>
        </div>
        <div className="grid2">
          <Field label="Email (untuk login)" hint="Kode verifikasi OTP dikirim ke email ini."><input type="email" required value={f.email} onChange={set('email')} placeholder="rina@gymku.com" /></Field>
          <Field label="No. HP"><input value={f.phone} onChange={set('phone')} placeholder="0812xxxxxxx" /></Field>
        </div>
        <div className="grid2">
          <Field label="Password" hint="Minimal 6 karakter"><input type="password" required minLength={6} value={f.password} onChange={set('password')} /></Field>
          <Field label="Ulangi password"><input type="password" required value={f.confirm} onChange={set('confirm')} /></Field>
        </div>

        <h4 className="form-section">Data gym</h4>
        <Field label="Nama gym" hint="Contoh: Iron Temple Surabaya"><input required minLength={3} value={f.gymName} onChange={set('gymName')} /></Field>
        <div className="grid2">
          <Field label="Kota"><input required minLength={2} value={f.city} onChange={set('city')} placeholder="Surabaya" /></Field>
          <Field label="Jam buka"><input value={f.openHours} onChange={set('openHours')} /></Field>
        </div>
        <Field label="Lokasi / alamat lengkap"><input required minLength={5} value={f.address} onChange={set('address')} placeholder="Jl. Raya Darmo No. 10" /></Field>

        <Field label="Gambar fasilitas" hint={`JPG/PNG/WEBP, maks ${MAX_MB} MB, sampai ${MAX_FILES} foto. Foto pertama jadi sampul di aplikasi.`}>
          <label className="dropzone">
            <input type="file" accept="image/jpeg,image/png,image/webp" multiple onChange={pick} hidden />
            <span>📷 Pilih foto fasilitas</span>
          </label>
        </Field>
        {previews.length > 0 && (
          <div className="thumbs">
            {previews.map((src, i) => (
              <div className="thumb" key={src}>
                <img src={src} alt={`Foto ${i + 1}`} />
                {i === 0 && <span className="cover-tag">Sampul</span>}
                <button type="button" aria-label="Hapus foto" onClick={() => setFiles(files.filter((_, j) => j !== i))}>✕</button>
              </div>
            ))}
          </div>
        )}

        <button className="btn btn-dark btn-block btn-shine" disabled={busy}>
          {busy ? (verified && verified.email === email ? 'Mendaftarkan…' : 'Mengirim kode…') : verified && verified.email === email ? 'Daftarkan Gym' : 'Kirim Kode Verifikasi'}
        </button>
        {verified && verified.email === email && <p className="match ok center">✓ Email {email} sudah terverifikasi</p>}
        <p className="muted center">Sudah punya akun? <Link to="/masuk">Masuk</Link></p>
      </form>
      )}

      {stage === 'otp' && (
        <div className="auth-card">
          <Stepper labels={STEPS} current={stepIndex} />
          <div className="step-in stagger" key="otp">
            <div className="stack">
              <h1>Verifikasi email</h1>
              <p className="muted">
                Kami mengirim kode 6 digit ke <b className="mail-chip">{email}</b>. Masukkan kode untuk memverifikasi email, lalu akun gym Anda langsung aktif.{' '}
                <button type="button" className="link-btn inline" disabled={busy} onClick={() => setStage('form')}>Ubah data / email</button>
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
                {otpStatus === 'ok'
                  ? '✓ Email terverifikasi. Membuat akun gym Anda…'
                  : otpMsg || (expired ? 'Kode kedaluwarsa. Kirim ulang kode baru.' : `Kode berlaku ${clock(expiry.left)}`)}
              </p>
              <button className="btn btn-dark btn-block btn-shine" disabled={busy || otp.length !== 6 || otpStatus === 'ok'} onClick={() => void verify(otp)}>
                {otpStatus === 'ok' ? 'Membuat akun…' : busy ? 'Memeriksa…' : 'Verifikasi dan Daftar'}
              </button>
              <button type="button" className="link-btn" disabled={resend.left > 0 || busy} onClick={() => void sendCode(true)}>
                {resend.left > 0 ? `Kirim ulang kode (${resend.left}s)` : 'Kirim ulang kode'}
              </button>
              <p className="muted center small">Tidak menerima email? Cek folder spam atau promosi.</p>
            </div>
          </div>
        </div>
      )}

      {stage === 'done' && (
        <div className="auth-card">
          <Stepper labels={STEPS} current={3} />
          <div className="step-in stagger" key="done">
            <div className="stack done">
              <SuccessCheck />
              <h1 className="center">Gym berhasil didaftarkan!</h1>
              <p className="muted center">Email terverifikasi dan akun admin sudah aktif. Mengalihkan ke dashboard…</p>
              <button className="btn btn-dark btn-block btn-shine" onClick={finish}>Buka Dashboard</button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
