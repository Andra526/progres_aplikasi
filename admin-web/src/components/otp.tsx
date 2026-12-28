import {
  useEffect,
  useRef,
  useState,
  type ClipboardEvent,
  type CSSProperties,
  type KeyboardEvent,
} from 'react';

/** Garis kecepatan memancar dari tengah (efek benturan ala sakuga). */
export function SpeedLines() {
  return (
    <span className="speed-lines" aria-hidden>
      {Array.from({ length: 16 }, (_, i) => (
        <i key={i} style={{ '--a': `${i * 22.5}deg`, '--d': `${(i % 4) * 25}ms` } as CSSProperties} />
      ))}
    </span>
  );
}

interface OtpProps {
  value: string;
  onChange: (v: string) => void;
  /** Dipanggil sekali saat semua digit terisi. */
  onComplete?: (v: string) => void;
  status?: 'idle' | 'error' | 'ok';
  /** Naikkan angka ini untuk memicu animasi getar (salah kode). */
  shakeKey?: number;
  disabled?: boolean;
  autoFocus?: boolean;
  length?: number;
}

/**
 * Kotak OTP 6 digit: pindah otomatis, tempel (paste), Backspace, panah kiri/kanan,
 * isi otomatis dari SMS/email. Efek: membal saat diisi, getar saat salah,
 * sapuan lime + garis kecepatan saat benar.
 */
export function OtpInput({
  value, onChange, onComplete, status = 'idle', shakeKey = 0, disabled, autoFocus, length = 6,
}: OtpProps) {
  const refs = useRef<(HTMLInputElement | null)[]>([]);
  const [popAt, setPopAt] = useState<number | null>(null);
  const [shaking, setShaking] = useState(false);
  const digits = Array.from({ length }, (_, i) => value[i] ?? '');

  useEffect(() => { if (autoFocus) refs.current[0]?.focus(); }, [autoFocus]);
  useEffect(() => { if (shakeKey) setShaking(true); }, [shakeKey]);

  const focusAt = (i: number) => refs.current[Math.max(0, Math.min(i, length - 1))]?.focus();

  const commit = (next: string, focus: number) => {
    const clean = next.replace(/\D/g, '').slice(0, length);
    onChange(clean);
    focusAt(focus);
    if (clean.length === length) onComplete?.(clean);
  };

  /** Masukkan digit mulai dari kotak i (tidak boleh melompati kotak kosong). */
  const put = (i: number, raw: string) => {
    const d = raw.replace(/\D/g, '');
    if (!d) return;
    const pos = Math.min(i, value.length);
    const next = value.slice(0, pos) + d + (d.length === 1 ? value.slice(pos + 1) : '');
    setPopAt(pos);
    commit(next, pos + d.length);
  };

  const onKeyDown = (i: number, e: KeyboardEvent<HTMLInputElement>) => {
    if (/^\d$/.test(e.key)) {
      e.preventDefault();
      put(i, e.key);
    } else if (e.key === 'Backspace') {
      e.preventDefault();
      if (digits[i]) onChange(value.slice(0, i) + value.slice(i + 1));
      else if (i > 0) { onChange(value.slice(0, i - 1) + value.slice(i)); focusAt(i - 1); }
    } else if (e.key === 'ArrowLeft') { e.preventDefault(); focusAt(i - 1); }
    else if (e.key === 'ArrowRight') { e.preventDefault(); focusAt(i + 1); }
  };

  const onPaste = (e: ClipboardEvent<HTMLInputElement>) => {
    e.preventDefault();
    const d = e.clipboardData.getData('text').replace(/\D/g, '');
    if (d) commit(d, d.length);
  };

  const cls = ['otp', status === 'error' && 'error', status === 'ok' && 'ok', shaking && 'shake']
    .filter(Boolean).join(' ');

  return (
    <div
      className={cls}
      role="group"
      aria-label={`Kode OTP ${length} digit`}
      onAnimationEnd={(e) => { if (e.animationName === 'otpShake') setShaking(false); }}
    >
      {digits.map((d, i) => (
        <input
          key={i}
          ref={(el) => { refs.current[i] = el; }}
          className={`otp-box${d ? ' filled' : ''}${popAt === i ? ' pop' : ''}`}
          style={{ '--i': i } as CSSProperties}
          inputMode="numeric"
          pattern="[0-9]*"
          maxLength={length}
          autoComplete={i === 0 ? 'one-time-code' : 'off'}
          aria-label={`Digit ${i + 1} dari ${length}`}
          value={d}
          disabled={disabled}
          onChange={(e) => put(i, e.target.value)}
          onKeyDown={(e) => onKeyDown(i, e)}
          onPaste={onPaste}
          onFocus={(e) => e.target.select()}
          onAnimationEnd={(e) => { if (e.animationName === 'otpPop') setPopAt(null); }}
        />
      ))}
      {status === 'ok' && <SpeedLines />}
    </div>
  );
}

/** Indikator langkah: segmen terisi dengan animasi, langkah aktif berwarna lime. */
export function Stepper({ labels, current }: { labels: string[]; current: number }) {
  return (
    <ol className="stepper" aria-label="Langkah">
      {labels.map((l, i) => (
        <li key={l} className={i < current ? 'done' : i === current ? 'now' : ''} aria-current={i === current ? 'step' : undefined}>
          <span className="bar" />
          <span className="lbl">{l}</span>
        </li>
      ))}
    </ol>
  );
}

const CONFETTI = Array.from({ length: 22 }, (_, i) => {
  const a = (i / 22) * Math.PI * 2;
  const r = 70 + (i % 5) * 16;
  return {
    x: Math.round(Math.cos(a) * r),
    y: Math.round(Math.sin(a) * r) - 10,
    rot: (i * 47) % 360,
    delay: (i % 6) * 40,
    color: ['#c8f03c', '#0d0d0c', '#aed42a', '#5d7a00'][i % 4],
  };
});

/** Centang sukses: lingkaran dan centang tergambar, cincin berdenyut, confetti meledak. */
export function SuccessCheck() {
  return (
    <div className="check-wrap" role="img" aria-label="Berhasil">
      <span className="check-pulse" />
      <svg viewBox="0 0 100 100" width="96" height="96" fill="none" strokeLinecap="round" strokeLinejoin="round">
        <circle className="check-ring" cx="50" cy="50" r="44" stroke="#0d0d0c" strokeWidth="5" />
        <path className="check-tick" d="M30 52l14 14 27-30" stroke="#0d0d0c" strokeWidth="7" />
      </svg>
      <span className="confetti" aria-hidden>
        {CONFETTI.map((c, i) => (
          <i
            key={i}
            style={{ '--x': `${c.x}px`, '--y': `${c.y}px`, '--r': `${c.rot}deg`, '--dl': `${c.delay + 500}ms`, '--c': c.color } as CSSProperties}
          />
        ))}
      </span>
    </div>
  );
}

/** Kekuatan password 0-4 untuk meter. */
export function passwordStrength(p: string): { level: 0 | 1 | 2 | 3 | 4; label: string } {
  if (!p) return { level: 0, label: '' };
  let s = 0;
  if (p.length >= 6) s++;
  if (p.length >= 10) s++;
  if (/[a-z]/.test(p) && /[A-Z]/.test(p)) s++;
  if (/\d/.test(p) && /[^A-Za-z0-9]/.test(p)) s++;
  const level = Math.max(1, s) as 1 | 2 | 3 | 4;
  return { level, label: ['', 'Lemah', 'Cukup', 'Kuat', 'Sangat kuat'][level] };
}
