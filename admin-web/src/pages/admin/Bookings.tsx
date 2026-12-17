import { useState } from 'react';
import { api } from '../../api';
import { Badge, Confirm, Empty, ErrorBox, Loading, PageHead, UTabs } from '../../components/ui';
import { GOAL_LABELS } from '../../format';
import { useFetch, withToast } from '../../hooks';
import type { Booking } from '../../types';

const STATUS: Record<Booking['status'], { label: string; tone: 'amber' | 'blue' | 'green' | 'red' | 'gray' }> = {
  PENDING: { label: 'Menunggu', tone: 'amber' },
  ACCEPTED: { label: 'Diterima', tone: 'blue' },
  COMPLETED: { label: 'Selesai', tone: 'green' },
  REJECTED: { label: 'Ditolak', tone: 'red' },
  CANCELLED: { label: 'Dibatalkan', tone: 'gray' },
};
type FilterId = 'ALL' | 'PENDING' | 'ACCEPTED' | 'COMPLETED' | 'CANCELLED';
const matches = (b: Booking, f: FilterId) => f === 'ALL' || b.status === f || (f === 'CANCELLED' && b.status === 'REJECTED');

const dayKey = (iso: string) => new Date(iso).toLocaleDateString('en-CA'); // YYYY-MM-DD, zona waktu lokal
const dayLabel = (key: string) => {
  const today = new Date().toLocaleDateString('en-CA');
  const yest = new Date(Date.now() - 86400000).toLocaleDateString('en-CA');
  const long = new Date(key + 'T12:00:00').toLocaleDateString('id-ID', { weekday: 'long', day: 'numeric', month: 'long' });
  if (key === today) return { tag: 'Hari ini', long };
  if (key === yest) return { tag: 'Kemarin', long };
  return { tag: null, long };
};
const clock = (iso: string) => new Date(iso).toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }).replace(':', '.');

export default function Bookings() {
  const { data, loading, error, reload } = useFetch<Booking[]>('/admin/bookings');
  const [f, setF] = useState<FilterId>('ALL');
  const [cancel, setCancel] = useState<Booking | null>(null);
  const [del, setDel] = useState<Booking | null>(null);

  if (loading) return <Loading />;
  if (error || !data) return <ErrorBox message={error ?? 'Data kosong'} onRetry={reload} />;

  const count = (id: FilterId) => data.filter((b) => matches(b, id)).length;
  const rows = data.filter((b) => matches(b, f)).sort((x, y) => +new Date(y.scheduledAt) - +new Date(x.scheduledAt));
  const groups = new Map<string, Booking[]>();
  rows.forEach((b) => { const k = dayKey(b.scheduledAt); groups.set(k, [...(groups.get(k) ?? []), b]); });

  return (
    <>
      <PageHead title="Booking & Sesi" sub="Permintaan booking PT dan laporan sesi latihan di cabang Anda." />
      <UTabs
        value={f} onChange={setF}
        tabs={[
          { id: 'ALL', label: 'Semua', count: count('ALL') },
          { id: 'PENDING', label: 'Menunggu', count: count('PENDING') },
          { id: 'ACCEPTED', label: 'Diterima', count: count('ACCEPTED') },
          { id: 'COMPLETED', label: 'Sesi selesai', count: count('COMPLETED') },
          { id: 'CANCELLED', label: 'Batal / tolak', count: count('CANCELLED') },
        ]}
      />
      {rows.length === 0 ? <div className="card"><Empty icon="📅" title="Belum ada booking" text="Booking dari member akan muncul di sini." /></div> : (
        [...groups.entries()].map(([key, list]) => {
          const d = dayLabel(key);
          return (
            <section key={key}>
              <div className="d-day">{d.tag && <b>{d.tag}</b>}{d.long}</div>
              {list.map((b) => (
                <div key={b.id} className={`d-bk ${b.status === 'PENDING' ? 'pending' : ''}`}>
                  <div className="d-t">{clock(b.scheduledAt)}<small>{b.durationMin} menit</small></div>
                  <div><strong>{b.client.name}</strong><small>{b.client.email}</small></div>
                  <div><strong>{b.trainer.user.name}</strong><small>{GOAL_LABELS[b.goalType] ?? b.goalType}</small></div>
                  <div>
                    {b.session ? (
                      <>
                        <div className="d-rep"><span>{b.session.attendance.replace('_', ' ')}</span><span>INTENSITAS {b.session.intensity}/10</span></div>
                        {b.session.notes && <small style={{ marginTop: 6 }}>{b.session.notes}</small>}
                      </>
                    ) : <small>{b.note || '—'}</small>}
                  </div>
                  <div className="d-end">
                    <Badge tone={STATUS[b.status].tone}>{STATUS[b.status].label}</Badge>
                    {(b.status === 'PENDING' || b.status === 'ACCEPTED') && <button className="btn btn-sm btn-ghost" onClick={() => setCancel(b)}>Batalkan</button>}
                    <button className="btn btn-sm btn-ghost danger" onClick={() => setDel(b)}>Hapus</button>
                  </div>
                </div>
              ))}
            </section>
          );
        })
      )}
      {cancel && <Confirm title="Batalkan booking?" confirmLabel="Batalkan booking" message={`Booking ${cancel.client.name} dengan ${cancel.trainer.user.name} akan dibatalkan.`} onClose={() => setCancel(null)}
        onConfirm={async () => { if (await withToast(api.patch(`/admin/bookings/${cancel.id}`, { status: 'CANCELLED' }), { loading: 'Membatalkan…', success: 'Booking dibatalkan' })) reload(); }} />}
      {del && <Confirm title="Hapus data booking?" message="Booking beserta laporan sesinya akan dihapus permanen." onClose={() => setDel(null)}
        onConfirm={async () => { if (await withToast(api.del(`/admin/bookings/${del.id}`), { loading: 'Menghapus…', success: 'Booking dihapus' })) reload(); }} />}
    </>
  );
}
