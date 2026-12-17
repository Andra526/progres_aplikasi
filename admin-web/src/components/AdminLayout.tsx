import { useState } from 'react';
import { NavLink, Navigate, Outlet, useNavigate } from 'react-router-dom';
import toast from 'react-hot-toast';
import { useAuth } from '../auth';
import { Icon, Logo, Loading, TopLine } from './ui';

const NAV = [
  { to: '/admin', end: true, label: 'Ringkasan', icon: 'overview' },
  { to: '/admin/cabang', label: 'Kelola Cabang', icon: 'building' },
  { to: '/admin/trainer', label: 'Personal Trainer', icon: 'trainer' },
  { to: '/admin/member', label: 'Member', icon: 'users' },
  { to: '/admin/booking', label: 'Booking & Sesi', icon: 'calendar' },
];

export default function AdminLayout() {
  const { user, ready, logout } = useAuth();
  const nav = useNavigate();
  const [leaving, setLeaving] = useState(false);
  if (leaving) return null; // sedang keluar: jangan alihkan ke /masuk
  if (!ready) return <Loading />;
  if (!user) return <Navigate to="/masuk" replace />;
  if (user.role === 'SUPERADMIN') return <Navigate to="/superadmin" replace />;

  return (
    <div className="shell">
      <aside className="sidebar">
        <Logo light />
        <div className="nav-label">Menu</div>
        <nav>
          {NAV.map((n) => (
            <NavLink key={n.to} to={n.to} end={n.end} className={({ isActive }) => `nav-item ${isActive ? 'active' : ''}`}>
              <Icon name={n.icon} /> <span>{n.label}</span>
            </NavLink>
          ))}
        </nav>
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
            onClick={() => { setLeaving(true); nav('/'); logout(); toast('Anda sudah keluar.'); }}
          >
            <Icon name="logout" size={16} /> Keluar
          </button>
        </div>
      </aside>
      <main className="content">
        <TopLine area="Admin" />
        <Outlet />
      </main>
    </div>
  );
}
