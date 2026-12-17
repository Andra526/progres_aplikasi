import { useEffect, type ReactNode } from 'react';
import { Link, useLocation } from 'react-router-dom';

export function Logo({ light = false }: { light?: boolean }) {
  return (
    <span className={`logo ${light ? 'logo-light' : ''}`}>
      {light ? (
        <img className="logo-img" src="/logo.png" alt="" />
      ) : (
        <span className="logo-tile"><img src="/logo.png" alt="" /></span>
      )}
      <span className="logo-word">Gym<em>Fit</em></span>
    </span>
  );
}

const ICONS: Record<string, string> = {
  overview: '<rect x="3" y="3" width="7" height="9"/><rect x="14" y="3" width="7" height="5"/><rect x="14" y="12" width="7" height="9"/><rect x="3" y="16" width="7" height="5"/>',
  building: '<path d="M3 21h18M5 21V7l7-4 7 4v14M9 21v-6h6v6M9 10h.01M15 10h.01"/>',
  trainer: '<circle cx="9" cy="8" r="4"/><path d="M2 21a7 7 0 0 1 14 0M16 11l2 2 4-4"/>',
  users: '<circle cx="9" cy="8" r="4"/><path d="M2 21a7 7 0 0 1 14 0M17 4a4 4 0 0 1 0 8M22 21a7 7 0 0 0-4-6"/>',
  calendar: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>',
  doc: '<path d="M6 3h9l4 4v14H6zM14 3v5h5M9 13h7M9 17h7"/>',
  logout: '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
  arrow: '<path d="M5 12h14M13 6l6 6-6 6"/>',
  check: '<path d="m5 12 5 5 9-10"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  edit: '<path d="M4 20h4L19 9l-4-4L4 16zM13.5 6.5l4 4"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="m21 21-4.3-4.3"/>',
  x: '<path d="M6 6l12 12M18 6 6 18"/>',
};

export function Icon({ name, size = 18 }: { name: keyof typeof ICONS | string; size?: number }) {
  return (
    <svg
      className="ico" width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor"
      strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden
      dangerouslySetInnerHTML={{ __html: ICONS[name] ?? '' }}
    />
  );
}

/** Deret angka utama (satu blok bergaris tipis, bukan kartu-kartu terpisah). */
export type Kpi = { label: string; value: string | number; sub?: string; to?: string; tone?: 'dark' | 'alert' };

export function KpiStrip({ items }: { items: Kpi[] }) {
  return (
    <div className="kpis" style={{ ['--n' as string]: items.length }}>
      {items.map((k) => {
        const inner = (
          <>
            <span className="kpi-label">{k.label}</span>
            <strong className="kpi-value">{k.value}</strong>
            {k.sub && <span className="kpi-sub">{k.sub}</span>}
          </>
        );
        const cls = `kpi ${k.tone ? `kpi-${k.tone}` : ''}`;
        return k.to ? <Link key={k.label} className={cls} to={k.to}>{inner}</Link> : <div key={k.label} className={cls}>{inner}</div>;
      })}
    </div>
  );
}

/** Baris tipis di atas konten: lokasi halaman + tanggal hari ini. */
export function TopLine({ area }: { area: string }) {
  const here = useLocation().pathname.split('/').filter(Boolean).slice(1).join(' / ').replace(/-/g, ' ');
  const today = new Date().toLocaleDateString('id-ID', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
  return (
    <div className="topline">
      <span>{area}{here ? ` / ${here}` : ' / ringkasan'}</span>
      <span>{today}</span>
    </div>
  );
}

export function greeting(d = new Date()) {
  const h = d.getHours();
  return h < 11 ? 'Selamat pagi' : h < 15 ? 'Selamat siang' : h < 18 ? 'Selamat sore' : 'Selamat malam';
}

export function Modal({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && onClose();
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);
  return (
    <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className="modal" role="dialog" aria-modal="true" aria-label={title}>
        <div className="modal-head">
          <h3>{title}</h3>
          <button className="icon-btn" onClick={onClose} aria-label="Tutup">✕</button>
        </div>
        {children}
      </div>
    </div>
  );
}

export function Confirm({
  title, message, confirmLabel = 'Hapus', onConfirm, onClose,
}: { title: string; message: string; confirmLabel?: string; onConfirm: () => void; onClose: () => void }) {
  return (
    <Modal title={title} onClose={onClose}>
      <p className="muted">{message}</p>
      <div className="modal-actions">
        <button className="btn btn-ghost" onClick={onClose}>Batal</button>
        <button className="btn btn-danger" onClick={() => { onClose(); onConfirm(); }}>{confirmLabel}</button>
      </div>
    </Modal>
  );
}

export function Field({ label, hint, children }: { label: string; hint?: string; children: ReactNode }) {
  return (
    <label className="field">
      <span className="field-label">{label}</span>
      {children}
      {hint && <span className="field-hint">{hint}</span>}
    </label>
  );
}

export function PageHead({ title, sub, action }: { title: string; sub?: string; action?: ReactNode }) {
  return (
    <div className="title-row">
      <div>
        <h1>{title}</h1>
        {sub && <p>{sub}</p>}
      </div>
      {action}
    </div>
  );
}

/** Tab bergaris bawah dengan jumlah di tiap tab. */
export function UTabs<T extends string>({
  tabs, value, onChange,
}: { tabs: { id: T; label: string; count?: number }[]; value: T; onChange: (id: T) => void }) {
  return (
    <div className="d-utabs" role="tablist">
      {tabs.map((t) => (
        <button key={t.id} role="tab" aria-selected={value === t.id} className={value === t.id ? 'on' : ''} onClick={() => onChange(t.id)}>
          {t.label}{t.count !== undefined && <span className="n">{t.count}</span>}
        </button>
      ))}
    </div>
  );
}

export const initials = (name: string) =>
  name.split(/\s+/).filter(Boolean).slice(0, 2).map((w) => w[0]!.toUpperCase()).join('') || '?';

export function Empty({ icon = '🗂️', title, text }: { icon?: string; title: string; text?: string }) {
  return (
    <div className="empty">
      <div className="empty-icon">{icon}</div>
      <strong>{title}</strong>
      {text && <p className="muted">{text}</p>}
    </div>
  );
}

export function Loading() {
  return <div className="loading"><span className="spinner" /> Memuat…</div>;
}

export function ErrorBox({ message, onRetry }: { message: string; onRetry: () => void }) {
  return (
    <div className="empty">
      <div className="empty-icon">⚠️</div>
      <strong>Gagal memuat data</strong>
      <p className="muted">{message}</p>
      <button className="btn btn-dark" onClick={onRetry}>Coba lagi</button>
    </div>
  );
}

export const Badge = ({ tone, children }: { tone: 'green' | 'gray' | 'amber' | 'red' | 'blue'; children: ReactNode }) => (
  <span className={`badge badge-${tone}`}>{children}</span>
);
