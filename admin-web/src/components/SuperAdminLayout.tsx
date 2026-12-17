import { useEffect, useState } from 'react';
import { NavLink, Navigate, Outlet, useNavigate } from 'react-router-dom';
import toast from 'react-hot-toast';
import { actingGym, api } from '../api';
import { useAuth } from '../auth';
import { Icon, Logo, Loading, TopLine } from './ui';

const NAV = [
  { to: '/superadmin', end: true, label: 'Ringkasan', icon: 'overview' },
  { to: '/superadmin/gym', label: 'Semua Cabang', icon: 'building' },
  { to: '/superadmin/pendaftaran', label: 'Pendaftaran PT', icon: 'doc' },
];
const GYM_NAV = [
  { to: '/superadmin/cabang', label: 'Kelola Cabang', icon: 'building' },
  { to: '/superadmin/trainer', label: 'Personal Trainer', icon: 'trainer' },
  { to: '/superadmin/member', label: 'Member', icon: 'users' },
  { to: '/superadmin/booking', label: 'Booking & Sesi', icon: 'calendar' },
];

type GymOption = { id: string; name: string; city: string };

export default function SuperAdminLayout() {
  const { user, ready, logout } = useAuth();
  const nav = useNavigate();
  const [leaving, setLeaving] = useState(false);
  const [gyms, setGyms] = useState<GymOption[]>([]);
  const [gymId, setGymId] = useState<string | null>(actingGym.get());

  // Daftar cabang untuk pemilih "Cabang aktif"; pilih cabang pertama bila belum ada.
  useEffect(() => {
    if (!user || user.role !== 'SUPERADMIN') return;
    const load = () => {
      api.get<GymOption[]>('/gyms').then((list) => {
        setGyms(list);
        const current = actingGym.get();
        if (!current || !list.some((g) => g.id === current)) {
          if (list[0]) actingGym.set(list[0].id); else actingGym.clear();
        }
        setGymId(actingGym.get());
      }).catch(() => { /* daftar kosong: pemilih disembunyikan */ });
    };
    load();
    // Dipicu halaman "Semua Cabang" saat cabang dibuat/dihapus atau tombol "Kelola" ditekan.
    window.addEventListener('gyms-changed', load);
    window.addEventListener('acting-gym', load);
    return () => {
      window.removeEventListener('gyms-changed', load);
      window.removeEventListener('acting-gym', load);
    };
  }, [user]);

  if (leaving) return null;
  if (!ready) return <Loading />;
  if (!user) return <Navigate to="/masuk" replace />;
  if (user.role !== 'SUPERADMIN') return <Navigate to="/admin" replace />;

  const link = (n: { to: string; end?: boolean; label: string; icon: string }) => (
    <NavLink key={n.to} to={n.to} end={n.end} className={({ isActive }) => `nav-item ${isActive ? 'active' : ''}`}>
      <Icon name={n.icon} /> <span>{n.label}</span>
    </NavLink>
  );

  return (
    <div className="shell">
      <aside className="sidebar">
        <Logo light />
        <span className="role-chip">SUPERADMIN</span>
        <div className="nav-label">Platform</div>
        <nav>{NAV.map(link)}</nav>
        <div className="nav-label">Kelola gym</div>
        {gyms.length > 0 && (
          <label className="gym-pick">
            <span>Cabang aktif</span>
            <select
              value={gymId ?? ''}
              onChange={(e) => { actingGym.set(e.target.value); setGymId(e.target.value); }}
            >
              {gyms.map((g) => <option key={g.id} value={g.id}>{g.name} · {g.city}</option>)}
            </select>
          </label>
        )}
        <nav>{GYM_NAV.map(link)}</nav>
        <div className="side-foot">
          <div className="who">
            <div className="avatar">{user.name.charAt(0).toUpperCase()}</div>
            <div>
              <strong>{user.name}</strong>
              <small>{user.email}</small>
            </div>
          </div>
          <button
            className="logout"
            onClick={() => { setLeaving(true); nav('/'); actingGym.clear(); logout(); toast('Anda sudah keluar.'); }}
          >
            <Icon name="logout" size={16} /> Keluar
          </button>
        </div>
      </aside>
      <main className="content">
        <TopLine area="Superadmin" />
        {/* key = cabang aktif, supaya halaman memuat ulang saat cabang diganti */}
        <Outlet key={gymId ?? 'none'} />
      </main>
    </div>
  );
}
