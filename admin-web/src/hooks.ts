import { useCallback, useEffect, useState } from 'react';
import toast from 'react-hot-toast';
import { api } from './api';

/** Ambil data dari API + status loading/error + fungsi reload. */
export function useFetch<T>(path: string) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  const load = useCallback(async () => {
    try {
      setError(null);
      setData(await api.get<T>(path));
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  }, [path]);

  useEffect(() => { setLoading(true); void load(); }, [load]);
  return { data, setData, error, loading, reload: load };
}

/** Jalankan aksi dengan toast loading → sukses/gagal. Mengembalikan hasil atau undefined bila gagal. */
export async function withToast<T>(
  action: Promise<T>,
  msgs: { loading: string; success: string },
): Promise<T | undefined> {
  try {
    return await toast.promise(action, {
      loading: msgs.loading,
      success: msgs.success,
      error: (e: Error) => e.message,
    });
  } catch {
    return undefined;
  }
}

/** Hitung mundur berbasis waktu nyata (tetap akurat walau tab sempat tidak aktif). */
export function useCountdown() {
  const [target, setTarget] = useState(0);
  const [now, setNow] = useState(() => Date.now());

  useEffect(() => {
    if (!target) return;
    const id = window.setInterval(() => {
      setNow(Date.now());
      if (Date.now() >= target) window.clearInterval(id);
    }, 250);
    return () => window.clearInterval(id);
  }, [target]);

  const start = useCallback((seconds: number) => {
    setNow(Date.now());
    setTarget(Date.now() + seconds * 1000);
  }, []);

  return { left: target ? Math.max(0, Math.ceil((target - now) / 1000)) : 0, start };
}

/** 125 -> "02:05" */
export const clock = (sec: number) =>
  `${String(Math.floor(sec / 60)).padStart(2, '0')}:${String(sec % 60).padStart(2, '0')}`;
