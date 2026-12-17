import { useState, type FormEvent } from 'react';
import { useNavigate } from 'react-router-dom';
import { actingGym, api } from '../../api';
import { Confirm, Empty, ErrorBox, Field, Icon, Loading, Modal } from '../../components/ui';
import { dateID } from '../../format';
import { useFetch, withToast } from '../../hooks';

interface GymRow {
  id: string; name: string; city: string; address: string; openHours: string; phone: string;
  createdAt: string;
  admins: { id: string; name: string; email: string }[];
  trainerCount: number; membershipCount: number; planCount: number;
}

interface Form {
  name: string; city: string; address: string; openHours: string; phone: string;
  adminName: string; adminEmail: string; adminPassword: string;
}
const blank: Form = { name: '', city: '', address: '', openHours: '06.00 - 22.00', phone: '', adminName: '', adminEmail: '', adminPassword: '' };

export default function Gyms() {
  const { data, loading, error, reload } = useFetch<GymRow[]>('/superadmin/gyms');
  const nav = useNavigate();
  const [form, setForm] = useState<Form | null>(null);
  const [del, setDel] = useState<GymRow | null>(null);

  if (loading) return <Loading />;
  if (error || !data) return <ErrorBox message={error ?? 'Data kosong'} onRetry={reload} />;

  const manage = (g: GymRow, to: string) => {
    actingGym.set(g.id);
    window.dispatchEvent(new Event('acting-gym')); // beri tahu sidebar agar pemilih cabang ikut berganti
    nav(to);
  };

  const save = async (e: FormEvent) => {
    e.preventDefault();
    if (!form) return;
    const body = Object.fromEntries(Object.entries(form).filter(([, v]) => String(v).trim() !== ''));
    const ok = await withToast(api.post('/superadmin/gyms', body), { loading: 'Membuat cabang…', success: 'Cabang berhasil dibuat' });
    if (ok) { setForm(null); reload(); window.dispatchEvent(new Event('gyms-changed')); }
  };

  return (
    <>
      <div className="title-row">
        <div>
          <h1>Semua Cabang</h1>
          <p>{data.length} cabang terdaftar. Pilih “Kelola” untuk mengatur paket, PT, member, dan booking cabang tersebut.</p>
        </div>
        <button className="btn btn-lime" onClick={() => setForm({ ...blank })}><Icon name="plus" size={16} /> Tambah cabang</button>
      </div>

      {data.length === 0 ? (
        <div className="card"><Empty icon="🏢" title="Belum ada cabang" text="Tambahkan cabang pertama." /></div>
      ) : (
        <div className="card table-wrap">
          <table>
            <thead><tr><th>Cabang</th><th>Admin</th><th>PT</th><th>Membership</th><th>Paket</th><th /></tr></thead>
            <tbody>
              {data.map((g) => (
                <tr key={g.id}>
                  <td><strong>{g.name}</strong><br /><small className="muted">{g.city} · dibuat {dateID(g.createdAt)}</small></td>
                  <td>
                    {g.admins.length === 0
                      ? <small className="muted">Belum ada admin</small>
                      : g.admins.map((a) => <div key={a.id}><strong>{a.name}</strong><br /><small className="muted">{a.email}</small></div>)}
                  </td>
                  <td className="mono2">{g.trainerCount}</td>
                  <td className="mono2">{g.membershipCount}</td>
                  <td className="mono2">{g.planCount}</td>
                  <td className="actions">
                    <button className="btn btn-sm btn-dark" onClick={() => manage(g, '/superadmin/cabang')}>Kelola</button>
                    <button className="btn btn-sm btn-ghost danger" onClick={() => setDel(g)}>Hapus</button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {form && (
        <Modal title="Tambah cabang baru" onClose={() => setForm(null)}>
          <form onSubmit={save} className="stack">
            <Field label="Nama gym / cabang"><input required autoFocus minLength={3} value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} placeholder="GymFit Kemang" /></Field>
            <div className="grid2">
              <Field label="Kota"><input required minLength={2} value={form.city} onChange={(e) => setForm({ ...form, city: e.target.value })} placeholder="Jakarta Selatan" /></Field>
              <Field label="No. telepon"><input value={form.phone} onChange={(e) => setForm({ ...form, phone: e.target.value })} /></Field>
            </div>
            <Field label="Alamat"><input required minLength={5} value={form.address} onChange={(e) => setForm({ ...form, address: e.target.value })} /></Field>
            <Field label="Jam buka"><input value={form.openHours} onChange={(e) => setForm({ ...form, openHours: e.target.value })} /></Field>

            <div className="form-sep">Akun admin cabang <small>(opsional — isi semua atau kosongkan semua)</small></div>
            <Field label="Nama admin"><input minLength={2} value={form.adminName} onChange={(e) => setForm({ ...form, adminName: e.target.value })} /></Field>
            <div className="grid2">
              <Field label="Email admin"><input type="email" value={form.adminEmail} onChange={(e) => setForm({ ...form, adminEmail: e.target.value })} /></Field>
              <Field label="Password"><input type="password" minLength={6} value={form.adminPassword} onChange={(e) => setForm({ ...form, adminPassword: e.target.value })} /></Field>
            </div>
            <div className="modal-actions"><button type="button" className="btn btn-ghost" onClick={() => setForm(null)}>Batal</button><button className="btn btn-dark">Buat cabang</button></div>
          </form>
        </Modal>
      )}

      {del && (
        <Confirm
          title={`Hapus ${del.name}?`}
          message="Paket, fasilitas, dan foto cabang ikut terhapus. Cabang yang masih punya PT, membership, atau pendaftaran PT tidak bisa dihapus. Akun admin cabang tidak dihapus, tetapi tidak lagi terhubung ke cabang."
          onClose={() => setDel(null)}
          onConfirm={async () => {
            const ok = await withToast(api.del(`/superadmin/gyms/${del.id}`), { loading: 'Menghapus…', success: 'Cabang dihapus' });
            if (ok) {
              if (actingGym.get() === del.id) actingGym.clear();
              reload();
              window.dispatchEvent(new Event('gyms-changed'));
            }
          }}
        />
      )}
    </>
  );
}
