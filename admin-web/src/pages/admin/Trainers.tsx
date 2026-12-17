import { useState, type FormEvent } from 'react';
import { api } from '../../api';
import { Confirm, Empty, ErrorBox, Field, Icon, Loading, Modal, PageHead, initials } from '../../components/ui';
import { useFetch, withToast } from '../../hooks';
import type { Trainer } from '../../types';

interface Form {
  id?: string;
  name: string; email: string; phone: string; password: string;
  specialization: string; experienceYears: number; bio: string;
}
const blank: Form = { name: '', email: '', phone: '', password: '', specialization: '', experienceYears: 0, bio: '' };

export default function Trainers() {
  const { data, loading, error, reload } = useFetch<Trainer[]>('/admin/trainers');
  const [edit, setEdit] = useState<Form | null>(null);
  const [del, setDel] = useState<Trainer | null>(null);
  const [off, setOff] = useState<Trainer | null>(null);
  const [q, setQ] = useState('');
  const [f, setF] = useState<'ALL' | 'ON' | 'OFF'>('ALL');

  if (loading) return <Loading />;
  if (error || !data) return <ErrorBox message={error ?? 'Data kosong'} onRetry={reload} />;

  const onCount = data.filter((t) => t.isActive).length;
  const rows = data.filter((t) =>
    (f === 'ALL' || (f === 'ON') === t.isActive) &&
    `${t.user.name} ${t.specialization}`.toLowerCase().includes(q.toLowerCase()));

  const save = async (e: FormEvent) => {
    e.preventDefault();
    if (!edit) return;
    const common = { name: edit.name, phone: edit.phone || undefined, specialization: edit.specialization, experienceYears: Number(edit.experienceYears), bio: edit.bio };
    const ok = edit.id
      ? await withToast(api.patch(`/admin/trainers/${edit.id}`, { ...common, ...(edit.password ? { password: edit.password } : {}) }), { loading: 'Menyimpan…', success: 'Data PT diperbarui' })
      : await withToast(api.post('/admin/trainers', { ...common, email: edit.email, password: edit.password }), { loading: 'Menambahkan PT…', success: 'PT ditambahkan — sudah bisa login di aplikasi' });
    if (ok) { setEdit(null); reload(); }
  };

  const toggle = async (t: Trainer, isActive: boolean) => {
    const ok = await withToast(api.patch(`/admin/trainers/${t.id}`, { isActive }), {
      loading: 'Memperbarui…',
      success: isActive ? `${t.user.name} diaktifkan kembali` : `${t.user.name} dinonaktifkan`,
    });
    if (ok) reload();
  };

  return (
    <>
      <PageHead title="Personal Trainer" sub="PT nonaktif tidak tampil dan tidak bisa dibooking di aplikasi."
        action={<button className="btn btn-dark" onClick={() => setEdit({ ...blank })}><Icon name="plus" size={16} /> Tambah PT</button>} />
      {data.length === 0 ? <div className="card"><Empty icon="🏋️" title="Belum ada Personal Trainer" text="Tambahkan PT pertama Anda agar member bisa booking sesi." /></div> : (
        <>
          <div className="d-toolbar2">
            <label className="d-sbox"><Icon name="search" size={16} /><input placeholder="Cari nama atau spesialisasi…" value={q} onChange={(e) => setQ(e.target.value)} /></label>
            {([['ALL', `Semua · ${data.length}`], ['ON', `Aktif · ${onCount}`], ['OFF', `Nonaktif · ${data.length - onCount}`]] as const).map(([id, label]) => (
              <button key={id} className={`d-chip ${f === id ? 'on' : ''}`} onClick={() => setF(id)}>{label}</button>
            ))}
          </div>
          {rows.length === 0 ? <div className="card"><Empty icon="🔍" title="Tidak ada yang cocok" text="Ubah kata kunci atau filter." /></div> : (
            <div className="d-roster">
              {rows.map((t) => (
                <div key={t.id} className={`d-tc ${t.isActive ? '' : 'off'}`}>
                  <div className="d-tc-top">
                    <div className="d-av">{initials(t.user.name)}</div>
                    <div><div className="d-nm">{t.user.name}</div><div className="d-sp">{t.specialization}</div></div>
                  </div>
                  <div className="d-tc-stats">
                    <div><b>{t.experienceYears}</b><span>Tahun</span></div>
                    <div><b>{t.rating ? t.rating.toFixed(1).replace('.', ',') : '–'}</b><span>Rating</span></div>
                    <div><b>{t._count.bookings}</b><span>Booking</span></div>
                  </div>
                  <div className="d-tc-bio">{t.bio || <span className="muted">Belum ada bio.</span>}</div>
                  <div className="d-tc-foot">
                    <button className="d-sw" onClick={() => (t.isActive ? setOff(t) : void toggle(t, true))} aria-label={t.isActive ? 'Nonaktifkan' : 'Aktifkan'}>
                      <span className={`d-tg ${t.isActive ? 'on' : ''}`} />{t.isActive ? 'Aktif' : 'Nonaktif'}
                    </button>
                    <div className="d-acts">
                      <button className="d-ibtn" aria-label="Ubah" onClick={() => setEdit({ id: t.id, name: t.user.name, email: t.user.email, phone: t.user.phone ?? '', password: '', specialization: t.specialization, experienceYears: t.experienceYears, bio: t.bio })}><Icon name="edit" size={16} /></button>
                      <button className="d-ibtn danger" aria-label="Hapus" onClick={() => setDel(t)}><Icon name="x" size={16} /></button>
                    </div>
                  </div>
                </div>
              ))}
            </div>
          )}
        </>
      )}

      {edit && (
        <Modal title={edit.id ? 'Ubah Personal Trainer' : 'Tambah Personal Trainer'} onClose={() => setEdit(null)}>
          <form onSubmit={save} className="stack">
            <Field label="Nama"><input required autoFocus minLength={2} value={edit.name} onChange={(e) => setEdit({ ...edit, name: e.target.value })} /></Field>
            <div className="grid2">
              <Field label="Email (login di aplikasi)"><input type="email" required disabled={!!edit.id} value={edit.email} onChange={(e) => setEdit({ ...edit, email: e.target.value })} /></Field>
              <Field label="No. HP"><input value={edit.phone} onChange={(e) => setEdit({ ...edit, phone: e.target.value })} /></Field>
            </div>
            <Field label={edit.id ? 'Password baru (kosongkan jika tidak diubah)' : 'Password'}>
              <input type="password" minLength={6} required={!edit.id} value={edit.password} onChange={(e) => setEdit({ ...edit, password: e.target.value })} />
            </Field>
            <div className="grid2">
              <Field label="Spesialisasi"><input required minLength={2} value={edit.specialization} onChange={(e) => setEdit({ ...edit, specialization: e.target.value })} placeholder="Strength & Conditioning" /></Field>
              <Field label="Pengalaman (tahun)"><input type="number" min={0} value={edit.experienceYears} onChange={(e) => setEdit({ ...edit, experienceYears: Number(e.target.value) })} /></Field>
            </div>
            <Field label="Bio singkat"><input value={edit.bio} onChange={(e) => setEdit({ ...edit, bio: e.target.value })} /></Field>
            <div className="modal-actions"><button type="button" className="btn btn-ghost" onClick={() => setEdit(null)}>Batal</button><button className="btn btn-dark">Simpan</button></div>
          </form>
        </Modal>
      )}
      {off && <Confirm title="Nonaktifkan PT?" confirmLabel="Nonaktifkan" message={`${off.user.name} akan disembunyikan dari aplikasi dan tidak bisa dibooking. Riwayat sesi tetap tersimpan.`} onClose={() => setOff(null)} onConfirm={() => void toggle(off, false)} />}
      {del && <Confirm title="Hapus PT permanen?" message={`${del.user.name} dan akunnya akan dihapus. PT yang punya riwayat booking tidak bisa dihapus — nonaktifkan saja.`} onClose={() => setDel(null)}
        onConfirm={async () => { if (await withToast(api.del(`/admin/trainers/${del.id}`), { loading: 'Menghapus…', success: 'PT dihapus' })) reload(); }} />}
    </>
  );
}
