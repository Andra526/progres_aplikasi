import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../database/prisma/prisma.service';

export type ActivityType = 'MEMBERSHIP' | 'BOOKING' | 'SESSION' | 'WORKOUT';

/** Status pembayaran untuk tampilan riwayat: PENDING (menunggu) | PAID (berhasil) | FAILED (gagal). */
export type PaymentState = 'PENDING' | 'PAID' | 'FAILED';

/** Data yang dibutuhkan app untuk melanjutkan pembayaran dari riwayat. */
export interface PaymentInfo {
  membershipId: string;
  status: PaymentState;
  /** Hanya terisi saat PENDING, supaya halaman bayar bisa dibuka lagi. */
  redirectUrl: string | null;
  planId: string;
  planName: string;
  price: number;
  durationDays: number;
  gymName: string;
}

export interface ActivityItem {
  id: string;
  type: ActivityType;
  title: string;
  subtitle: string;
  at: Date;
  payment?: PaymentInfo;
}

const DAY_MS = 24 * 60 * 60 * 1000;
const MIN_MS = 60 * 1000;
/** Tagihan PENDING lebih tua dari ini dianggap kedaluwarsa (Snap berlaku 60 menit). */
const PENDING_TTL_MIN = 70;

const BOOKING_TITLE: Record<string, string> = {
  PENDING: 'Request sesi dikirim',
  ACCEPTED: 'Sesi disetujui PT',
  REJECTED: 'Sesi ditolak PT',
  CANCELLED: 'Sesi dibatalkan',
};

@Injectable()
export class ActivityService {
  constructor(private readonly prisma: PrismaService) {}

  /** Log aktivitas MILIK member yang login, gabungan dari beberapa sumber. */
  async forMember(clientId: string, limit = 50) {
    const weekAgo = new Date(Date.now() - 7 * DAY_MS);

    const [memberships, bookings, sessions, logs, workoutsThisWeek, totalWorkouts] =
      await Promise.all([
        this.prisma.gymMembership.findMany({
          where: { userId: clientId, status: { in: ['PENDING', 'ACTIVE', 'EXPIRED', 'FAILED'] } },
          include: { gym: true, plan: true },
          orderBy: { createdAt: 'desc' },
          take: limit,
        }),
        this.prisma.booking.findMany({
          where: { clientId, status: { in: ['PENDING', 'ACCEPTED', 'REJECTED', 'CANCELLED'] } },
          include: { trainer: { select: { user: { select: { name: true } } } } },
          orderBy: { updatedAt: 'desc' },
          take: limit,
        }),
        this.prisma.trainingSession.findMany({
          where: { booking: { clientId } },
          include: {
            booking: { include: { trainer: { select: { user: { select: { name: true } } } } } },
          },
          orderBy: { completedAt: 'desc' },
          take: limit,
        }),
        this.prisma.workoutLog.findMany({
          where: { clientId },
          orderBy: { createdAt: 'desc' },
          take: limit,
        }),
        this.prisma.workoutLog.count({ where: { clientId, createdAt: { gte: weekAgo } } }),
        this.prisma.workoutLog.count({ where: { clientId } }),
      ]);

    const items: ActivityItem[] = [
      ...memberships.map((m) => {
        // PENDING yang sudah lewat masa berlakunya ditampilkan sebagai gagal.
        const stale = m.status === 'PENDING' && m.createdAt.getTime() < Date.now() - PENDING_TTL_MIN * MIN_MS;
        const state: PaymentState =
          m.status === 'PENDING' && !stale ? 'PENDING' : m.status === 'FAILED' || stale ? 'FAILED' : 'PAID';
        const title =
          state === 'PENDING'
            ? `Menunggu pembayaran Membership ${m.plan.name}`
            : state === 'FAILED'
              ? `Pembayaran Membership ${m.plan.name} gagal`
              : `Membership ${m.plan.name} dibeli`;
        return {
          id: `m-${m.id}`,
          type: 'MEMBERSHIP' as const,
          title,
          subtitle: m.gym.name,
          at: m.createdAt,
          payment: {
            membershipId: m.id,
            status: state,
            redirectUrl: state === 'PENDING' ? m.redirectUrl : null,
            planId: m.planId,
            planName: m.plan.name,
            price: m.price,
            durationDays: m.plan.durationDays,
            gymName: m.gym.name,
          },
        };
      }),
      ...bookings.map((b) => ({
        id: `b-${b.id}`,
        type: 'BOOKING' as const,
        title: BOOKING_TITLE[b.status] ?? 'Booking diperbarui',
        subtitle: `PT ${b.trainer.user.name}`,
        at: b.status === 'PENDING' ? b.createdAt : b.updatedAt,
      })),
      ...sessions.map((s) => ({
        id: `s-${s.id}`,
        type: 'SESSION' as const,
        title: 'Sesi latihan selesai',
        subtitle: `Bersama ${s.booking.trainer.user.name} • intensitas ${s.intensity}/10`,
        at: s.completedAt,
      })),
      ...logs.map((l) => ({
        id: `w-${l.id}`,
        type: 'WORKOUT' as const,
        title: 'Menyelesaikan gerakan',
        subtitle: l.exerciseName,
        at: l.createdAt,
      })),
    ]
      .sort((a, b) => b.at.getTime() - a.at.getTime())
      .slice(0, limit);

    return {
      stats: {
        sessionsCompleted: sessions.length,
        workoutsThisWeek,
        totalWorkouts,
      },
      items,
    };
  }
}
