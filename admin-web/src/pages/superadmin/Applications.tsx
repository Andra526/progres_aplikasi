import { useEffect, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { Badge, Empty, ErrorBox, Loading, PageHead } from '../../components/ui';
import { dateTimeID } from '../../format';
import { useFetch } from '../../hooks';
import type { AppStatus, TrainerApplication } from '../../types';

export const STATUS_TONE: Record<AppStatus, 'amber' | 'green' | 'red'> = { PENDING: 'amber', APPROVED: 'green', REJECTED: 'red' };
export const STATUS_LABEL: Record<AppStatus, string> = { PENDING: 'Menunggu', APPROVED: 'Diterima', REJECTED: 'Ditolak' };

const TABS: { key: string; label: string }[] = [
  { key: '', label: 'Semua' },
  { key: 'PENDING', label: 'Menunggu' },
  { key: 'APPROVED', label: 'Diterima' },
  { key: 'REJECTED', label: 'Ditolak' },
];

export default function Applications() {
  const [params, setParams] = useSearchParams();
  const status = params.get('status') ?? '';
  const [q, setQ] = useState('');
  const [debounced, setDebounced] = useState('');
  useEffect(() => {
    const t = setTimeout(() => setDebounced(q), 300);
    return () => clearTimeout(t);
  }, [q]);

  const qs = new URLSearchParams();
  if (status) qs.set('status', status);
  if (debounced.trim()) qs.set('q', debounced.trim());
  const { data, loading, error, reload } = useFetch<TrainerApplication[]>(`/superadmin/trainer-applications?${qs}`);

  return (
    <>
      <PageHead title="Pendaftaran Personal Trainer" sub="Periksa data & berkas pendaftar, lalu terima atau tolak." />
      <div className="toolbar">
        <div className="tabs">
          {TABS.map((t) => (
            <button key={t.key} className={`tab ${status === t.key ? 'active' : ''}`} onClick={() => setParams(t.key ? { status: t.key } : {})}>
              {t.label}
            </button>
          ))}
        </div>
        <input className="search" placeholder="Cari nama, email, atau kode…" value={q} onChange={(e) => setQ(e.target.value)} />
      </div>

      {loading ? <Loading /> : error || !data ? <ErrorBox message={error ?? 'Data kosong'} onRetry={reload} /> : (
        <div className="card table-wrap">
          {data.length === 0 ? <Empty icon="📭" title="Tidak ada pendaftaran" text="Coba ubah filter atau kata kunci." /> : (
            <table>
              <thead><tr><th>Pendaftar</th><th>Cabang</th><th>Spesialisasi</th><th>Masuk</th><th>Status</th><th /></tr></thead>
              <tbody>
                {data.map((r) => (
                  <tr key={r.id}>
                    <td><strong>{r.name}</strong><br /><span className="muted">{r.email} · {r.code}</span></td>
                    <td>{r.gym.name}</td>
                    <td>{r.specialization}<br /><span className="muted">{r.experienceYears} th pengalaman</span></td>
                    <td>{dateTimeID(r.createdAt)}</td>
                    <td><Badge tone={STATUS_TONE[r.status]}>{STATUS_LABEL[r.status]}</Badge></td>
                    <td className="actions"><Link className="btn btn-sm btn-dark" to={`/superadmin/pendaftaran/${r.id}`}>Buka</Link></td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      )}
    </>
  );
}
