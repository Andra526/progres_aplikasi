import { Link } from 'react-router-dom';
import { Empty, ErrorBox, KpiStrip, Loading } from '../../components/ui';
import { dateTimeID } from '../../format';
import { useFetch } from '../../hooks';
import type { SuperStats } from '../../types';

export default function SuperDashboard() {
  const { data, loading, error, reload } = useFetch<SuperStats>('/superadmin/stats');
  if (loading) return <Loading />;
  if (error || !data) return <ErrorBox message={error ?? 'Data kosong'} onRetry={reload} />;
  const a = data.applications;

  return (
    <>
      <header className="dash-head">
        <p className="eyebrow">Superadmin</p>
        <h1>Pendaftaran PT dan kondisi sistem.</h1>
      </header>
      <KpiStrip
        items={[
          { label: 'Menunggu verifikasi', value: a.pending, sub: 'perlu ditinjau', to: '/superadmin/pendaftaran?status=PENDING', tone: a.pending > 0 ? 'alert' : 'dark' },
          { label: 'PT diterima', value: a.approved },
          { label: 'PT ditolak', value: a.rejected },
          { label: 'Cabang gym', value: data.gyms },
          { label: 'PT aktif', value: data.trainers },
          { label: 'Member', value: data.members },
        ]}
      />

      <section className="panel">
        <div className="panel-head">
          <h2 className="panel-title">Antrean terlama</h2>
          <Link className="btn btn-sm btn-outline" to="/superadmin/pendaftaran">Lihat semua</Link>
        </div>
        {data.oldestPending.length === 0 ? (
          <Empty icon="✓" title="Tidak ada antrean" text="Semua pendaftaran PT sudah ditinjau." />
        ) : (
          <div className="table-wrap">
            <table>
              <thead><tr><th>Pendaftar</th><th>Cabang</th><th>Spesialisasi</th><th>Masuk</th><th /></tr></thead>
              <tbody>
                {data.oldestPending.map((r) => (
                  <tr key={r.id}>
                    <td><strong>{r.name}</strong><br /><span className="muted">{r.email}</span></td>
                    <td>{(r as unknown as { gym: { name: string } }).gym.name}</td>
                    <td>{r.specialization}</td>
                    <td>{dateTimeID(r.createdAt)}</td>
                    <td className="actions"><Link className="btn btn-sm btn-dark" to={`/superadmin/pendaftaran/${r.id}`}>Tinjau</Link></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </>
  );
}
