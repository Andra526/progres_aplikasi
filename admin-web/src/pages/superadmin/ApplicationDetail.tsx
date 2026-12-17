import { useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { API_URL, api, tokenStore } from '../../api';
import { Badge, ErrorBox, Field, Loading, Modal, PageHead } from '../../components/ui';
import { dateTimeID } from '../../format';
import { useFetch, withToast } from '../../hooks';
import type { TrainerApplication } from '../../types';
import { STATUS_LABEL, STATUS_TONE } from './Applications';

type Kind = 'photo' | 'ktp' | 'cv' | 'certificate';
const DOCS: { kind: Kind; label: string; file: keyof TrainerApplication }[] = [
  { kind: 'photo', label: 'Foto', file: 'photoFile' },
  { kind: 'ktp', label: 'KTP', file: 'ktpFile' },
  { kind: 'cv', label: 'CV', file: 'cvFile' },
  { kind: 'certificate', label: 'Sertifikat', file: 'certificateFile' },
];

/** Berkas privat: diambil dengan token lalu ditampilkan lewat blob (tidak ada URL publik). */
function DocCard({ id, kind, label, fileName }: { id: string; kind: Kind; label: string; fileName: string }) {
  const [url, setUrl] = useState<string | null>(null);
  const [type, setType] = useState('');
  const [err, setErr] = useState(false);

  useEffect(() => {
    let revoked: string | null = null;
    let cancelled = false;
    fetch(`${API_URL}/superadmin/trainer-applications/${id}/files/${kind}`, {
      headers: { Authorization: `Bearer ${tokenStore.get() ?? ''}` },
    })
      .then((r) => (r.ok ? r.blob() : Promise.reject()))
      .then((b) => {
        if (cancelled) return;
        revoked = URL.createObjectURL(b);
        setType(b.type);
        setUrl(revoked);
      })
      .catch(() => !cancelled && setErr(true));
    return () => { cancelled = true; if (revoked) URL.revokeObjectURL(revoked); };
  }, [id, kind]);

  const isImage = type.startsWith('image/');
  return (
    <div className="doc-card">
      <div className="doc-head"><strong>{label}</strong><span className="muted">{fileName.split('.').pop()?.toUpperCase()}</span></div>
      {err ? <div className="doc-empty">Berkas tidak dapat dimuat</div>
        : !url ? <div className="doc-empty">Memuat…</div>
        : isImage ? <a href={url} target="_blank" rel="noreferrer"><img src={url} alt={label} className="doc-img" /></a>
        : <div className="doc-empty">📄 Dokumen PDF</div>}
      {url && <a className="btn btn-sm btn-outline" href={url} target="_blank" rel="noreferrer">Buka {isImage ? 'ukuran penuh' : 'PDF'}</a>}
    </div>
  );
}

export default function ApplicationDetail() {
  const { id = '' } = useParams();
  const { data, loading, error, reload } = useFetch<TrainerApplication>(`/superadmin/trainer-applications/${id}`);
  const [mode, setMode] = useState<'approve' | 'reject' | null>(null);
  const [note, setNote] = useState('');

  if (loading) return <Loading />;
  if (error || !data) return <ErrorBox message={error ?? 'Data kosong'} onRetry={reload} />;

  const submit = async () => {
    if (!mode) return;
    const ok = await withToast(api.patch(`/superadmin/trainer-applications/${id}/${mode}`, { note }), {
      loading: 'Menyimpan keputusan…',
      success: mode === 'approve' ? 'Disetujui — akun PT aktif & email dikirim' : 'Pendaftaran ditolak',
    });
    if (ok) { setMode(null); setNote(''); reload(); }
  };

  const steps = [
    { label: 'Registrasi berhasil', at: data.createdAt, tone: 'done' },
    { label: 'Menunggu verifikasi', at: data.status === 'PENDING' ? null : data.createdAt, tone: data.status === 'PENDING' ? 'now' : 'done' },
    {
      label: data.status === 'REJECTED' ? 'Ditolak' : 'Akun aktif',
      at: data.reviewedAt,
      tone: data.status === 'APPROVED' ? 'done' : data.status === 'REJECTED' ? 'bad' : 'todo',
    },
  ];

  return (
    <>
      <PageHead
        title={data.name}
        sub={`Kode ${data.code} · masuk ${dateTimeID(data.createdAt)}`}
        action={<Link className="btn btn-outline" to="/superadmin/pendaftaran">← Kembali</Link>}
      />

      <div className="detail-grid">
        <div className="stack">
          <div className="card">
            <div className="card-head"><h3>Data pendaftar</h3><Badge tone={STATUS_TONE[data.status]}>{STATUS_LABEL[data.status]}</Badge></div>
            <dl className="kv">
              <dt>Nama</dt><dd>{data.name}</dd>
              <dt>Email aktif</dt><dd>{data.email}</dd>
              <dt>No. HP</dt><dd>{data.phone}</dd>
              <dt>Cabang tujuan</dt><dd>{data.gym.name} ({data.gym.city})</dd>
              <dt>Spesialisasi</dt><dd>{data.specialization}</dd>
              <dt>Pengalaman</dt><dd>{data.experienceYears} tahun</dd>
              <dt>Sertifikasi</dt><dd>{data.certificateName}</dd>
              <dt>Bio</dt><dd>{data.bio || '—'}</dd>
            </dl>
          </div>

          <div className="card">
            <div className="card-head"><h3>Berkas pendukung</h3></div>
            <div className="doc-grid">
              {DOCS.map((d) => <DocCard key={d.kind} id={id} kind={d.kind} label={d.label} fileName={String(data[d.file])} />)}
            </div>
          </div>
        </div>

        <div className="stack">
          <div className="card">
            <div className="card-head"><h3>Status</h3></div>
            <ol className="timeline">
              {steps.map((s) => (
                <li key={s.label} className={`tl-${s.tone}`}>
                  <span className="tl-dot" />
                  <div><strong>{s.label}</strong>{s.at && <small>{dateTimeID(s.at)}</small>}</div>
                </li>
              ))}
            </ol>
            {data.reviewNote && <div className="notice-box"><strong>Catatan:</strong> {data.reviewNote}</div>}
          </div>

          {data.status === 'PENDING' && (
            <div className="card">
              <div className="card-head"><h3>Keputusan</h3></div>
              <p className="muted" style={{ marginBottom: 12 }}>Periksa foto, KTP, CV, dan sertifikat sebelum memutuskan. Pendaftar menerima email hasilnya.</p>
              <div className="row-gap">
                <button className="btn btn-lime grow" onClick={() => setMode('approve')}>✓ Terima</button>
                <button className="btn btn-danger grow" onClick={() => setMode('reject')}>✕ Tolak</button>
              </div>
            </div>
          )}
        </div>
      </div>

      {mode && (
        <Modal title={mode === 'approve' ? `Terima ${data.name}?` : `Tolak ${data.name}?`} onClose={() => setMode(null)}>
          <p className="muted" style={{ marginBottom: 12 }}>
            {mode === 'approve'
              ? 'Akun Personal Trainer akan langsung dibuat dan bisa login di aplikasi.'
              : 'Pendaftar akan melihat alasan ini di status pendaftarannya.'}
          </p>
          <Field label={mode === 'approve' ? 'Catatan (opsional)' : 'Alasan penolakan (wajib)'}>
            <textarea rows={3} value={note} onChange={(e) => setNote(e.target.value)} maxLength={500} />
          </Field>
          <div className="row-gap" style={{ marginTop: 14 }}>
            <button className="btn btn-ghost" onClick={() => setMode(null)}>Batal</button>
            <button
              className={`btn ${mode === 'approve' ? 'btn-lime' : 'btn-danger'}`}
              disabled={mode === 'reject' && note.trim().length < 5}
              onClick={submit}
            >
              {mode === 'approve' ? 'Ya, terima' : 'Ya, tolak'}
            </button>
          </div>
        </Modal>
      )}
    </>
  );
}
