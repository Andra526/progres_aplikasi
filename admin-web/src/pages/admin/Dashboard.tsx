import { Link } from 'react-router-dom';
import { useAuth } from '../../auth';
import { ErrorBox, Icon, KpiStrip, Loading, greeting } from '../../components/ui';
import { rupiah } from '../../format';
import { useFetch } from '../../hooks';
import type { Dashboard } from '../../types';

const nf = (n: number) => n.toLocaleString('id-ID');

export default function DashboardPage() {
  const { user } = useAuth();
  const { data: d, loading, error, reload } = useFetch<Dashboard>('/admin/dashboard');
  if (loading) return <Loading />;
  if (error || !d) return <ErrorBox message={error ?? 'Data kosong'} onRetry={reload} />;

  const steps = [
    { done: d.checklist.hasPlans, text: 'Buat paket harga', hint: 'Member memilih paket saat bergabung', to: '/admin/cabang?tab=paket' },
    { done: d.checklist.hasPhotos, text: 'Unggah foto fasilitas', hint: 'Foto tampil di halaman gym pada aplikasi', to: '/admin/cabang?tab=foto' },
    { done: d.checklist.hasTrainers, text: 'Tambahkan Personal Trainer', hint: 'PT bisa menerima booking sesi', to: '/admin/trainer' },
  ];
  const doneCount = steps.filter((s) => s.done).length;
  const monthShare = d.revenueTotal > 0 ? Math.round((d.revenueThisMonth / d.revenueTotal) * 100) : 0;

  return (
    <>
      <header className="dash-head">
        <p className="eyebrow">{d.gymName}</p>
        <h1>{greeting()}, {user?.name.split(' ')[0]}.</h1>
      </header>

      <KpiStrip
        items={[
          { label: 'Pendapatan bulan ini', value: rupiah(d.revenueThisMonth), sub: `dari total ${rupiah(d.revenueTotal)}`, tone: 'dark' },
          { label: 'Member aktif', value: nf(d.activeMembers), sub: 'membership berlaku' },
          { label: 'Personal Trainer', value: nf(d.trainers), sub: 'PT aktif' },
          { label: 'Sesi minggu ini', value: nf(d.sessionsThisWeek), sub: 'diterima & selesai' },
        ]}
      />

      <div className="dash-grid">
        <section className="panel">
          <h2 className="panel-title">Perlu tindakan</h2>
          {d.pendingBookings > 0 ? (
            <Link to="/admin/booking" className="action-row">
              <span className="action-num">{d.pendingBookings}</span>
              <span className="action-text">
                <strong>Permintaan booking menunggu respons PT</strong>
                <small>Sesi belum diterima atau ditolak oleh trainer.</small>
              </span>
              <Icon name="arrow" />
            </Link>
          ) : (
            <p className="clear"><Icon name="check" size={16} /> Tidak ada yang menunggu. Semua booking sudah direspons.</p>
          )}

          <h2 className="panel-title second">Komposisi pendapatan</h2>
          <div className="split">
            <div className="split-bar"><i style={{ width: `${monthShare}%` }} /></div>
            <div className="split-legend">
              <span><b>{rupiah(d.revenueThisMonth)}</b> bulan ini</span>
              <span className="muted">{monthShare}% dari {rupiah(d.revenueTotal)}</span>
            </div>
          </div>
        </section>

        <section className="panel">
          <div className="panel-head">
            <h2 className="panel-title">Kelengkapan cabang</h2>
            <span className="mono">{doneCount}/{steps.length}</span>
          </div>
          <div className="segbar">
            {steps.map((s) => <i key={s.text} className={s.done ? 'on' : ''} />)}
          </div>
          <ol className="steps-list">
            {steps.map((s, i) => (
              <li key={s.text} className={s.done ? 'done' : ''}>
                <span className="step-mark">{s.done ? <Icon name="check" size={13} /> : i + 1}</span>
                <span className="step-body">
                  {s.done ? <strong>{s.text}</strong> : <Link to={s.to}><strong>{s.text}</strong></Link>}
                  <small>{s.hint}</small>
                </span>
              </li>
            ))}
          </ol>
        </section>
      </div>
    </>
  );
}
