import {
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma/prisma.service';
import { MidtransPayload, MidtransService } from './midtrans.service';

const DAY_MS = 24 * 60 * 60 * 1000;
const MIN_MS = 60 * 1000;
/** Transaksi Snap kedaluwarsa setelah ini (menit); PENDING lebih lama dianggap gagal. */
const PAY_WINDOW_MIN = 60;
/** Status membership yang sudah dibayar (dipakai untuk riwayat & pendapatan). */
export const PAID_STATUSES = ['ACTIVE', 'EXPIRED'];

@Injectable()
export class GymMembershipsService {
  private readonly log = new Logger(GymMembershipsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly midtrans: MidtransService,
  ) {}

  /**
   * Mulai pembelian paket.
   * - Midtrans aktif: buat membership berstatus PENDING + halaman bayar (redirectUrl);
   *   baru menjadi ACTIVE setelah pembayaran lunas (webhook / cek status).
   * - Tanpa MIDTRANS_SERVER_KEY di non-production: simulasi, langsung ACTIVE (untuk dev lokal).
   */
  async purchase(userId: string, planId: string) {
    const plan = await this.prisma.gymPlan.findUnique({
      where: { id: planId },
      include: { gym: true },
    });
    if (!plan) throw new NotFoundException('Paket tidak ditemukan');

    if (!this.midtrans.configured) {
      if (process.env.NODE_ENV === 'production') {
        throw new ServiceUnavailableException('Pembayaran belum dikonfigurasi. Hubungi admin.');
      }
      return this.simulatePurchase(userId, plan);
    }

    // Pakai ulang tagihan yang masih berlaku agar tidak menumpuk PENDING.
    const reusable = await this.prisma.gymMembership.findFirst({
      where: {
        userId,
        planId: plan.id,
        status: 'PENDING',
        redirectUrl: { not: null },
        createdAt: { gt: new Date(Date.now() - (PAY_WINDOW_MIN - 10) * MIN_MS) },
      },
      include: { gym: true, plan: true },
      orderBy: { createdAt: 'desc' },
    });
    if (reusable) return this.withRemaining(reusable);

    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    if (!user) throw new NotFoundException('Pengguna tidak ditemukan');

    // endDate sementara; tanggal sebenarnya dihitung saat pembayaran lunas.
    const pending = await this.prisma.gymMembership.create({
      data: {
        userId,
        gymId: plan.gymId,
        planId: plan.id,
        price: plan.price,
        status: 'PENDING',
        endDate: new Date(Date.now() + plan.durationDays * DAY_MS),
      },
    });

    try {
      const orderId = `GYMFIT-${pending.id}`;
      const snap = await this.midtrans.createSnap({
        orderId,
        amount: plan.price,
        itemId: plan.id,
        itemName: `Membership ${plan.name} - ${plan.gym.name}`,
        customer: { name: user.name, email: user.email, phone: user.phone },
        expiryMinutes: PAY_WINDOW_MIN,
      });
      const updated = await this.prisma.gymMembership.update({
        where: { id: pending.id },
        data: { orderId, redirectUrl: snap.redirectUrl },
        include: { gym: true, plan: true },
      });
      return this.withRemaining(updated);
    } catch (e) {
      await this.prisma.gymMembership.delete({ where: { id: pending.id } }).catch(() => undefined);
      throw e;
    }
  }

  private async simulatePurchase(userId: string, plan: { id: string; gymId: string; price: number; durationDays: number }) {
    const current = await this.findActiveForGym(userId, plan.gymId);
    const start = current ? current.endDate : new Date();
    const end = new Date(start.getTime() + plan.durationDays * DAY_MS);
    const membership = await this.prisma.gymMembership.create({
      data: {
        userId,
        gymId: plan.gymId,
        planId: plan.id,
        price: plan.price,
        startDate: start,
        endDate: end,
        status: 'ACTIVE',
        paidAt: new Date(),
      },
      include: { gym: true, plan: true },
    });
    return this.withRemaining(membership);
  }

  /** Status pembayaran milik member; menyinkronkan ke Midtrans selagi PENDING. */
  async paymentStatus(userId: string, id: string) {
    let m = await this.prisma.gymMembership.findFirst({
      where: { id, userId },
      include: { gym: true, plan: true },
    });
    if (!m) throw new NotFoundException('Pembayaran tidak ditemukan');

    if (m.status === 'PENDING') {
      if (m.orderId && this.midtrans.configured) {
        try {
          const payload = await this.midtrans.getStatus(m.orderId);
          if (payload) await this.applyPayment(m.id, payload);
        } catch (e) {
          this.log.warn(`Sinkron status ${m.orderId} gagal: ${(e as Error).message}`);
        }
      }
      await this.failStalePending(m.id);
      m = await this.prisma.gymMembership.findFirst({
        where: { id, userId },
        include: { gym: true, plan: true },
      });
      if (!m) throw new NotFoundException('Pembayaran tidak ditemukan');
    }
    return { status: m.status, membership: this.withRemaining(m) };
  }

  /** Dipanggil webhook Midtrans. Tanda tangan diverifikasi, lalu status dikonfirmasi ulang ke Midtrans. */
  async handleNotification(body: MidtransPayload) {
    if (!this.midtrans.verifySignature(body)) {
      throw new ForbiddenException('Signature tidak valid');
    }
    const m = await this.prisma.gymMembership.findUnique({ where: { orderId: String(body.order_id) } });
    if (!m) return { ok: true }; // order tidak dikenal (mis. tes notifikasi) -> abaikan

    // Sumber kebenaran: status dari API Midtrans, bukan isi body notifikasi.
    const payload = await this.midtrans.getStatus(m.orderId as string);
    if (payload) await this.applyPayment(m.id, payload);
    return { ok: true };
  }

  /** Terapkan hasil pembayaran. Aman dipanggil berulang (idempoten). */
  private async applyPayment(membershipId: string, payload: MidtransPayload) {
    const outcome = MidtransService.resolve(payload);
    if (outcome === 'PENDING') return;

    const m = await this.prisma.gymMembership.findUnique({
      where: { id: membershipId },
      include: { plan: true },
    });
    if (!m || m.status !== 'PENDING') return;

    if (outcome === 'FAILED') {
      await this.prisma.gymMembership.updateMany({
        where: { id: m.id, status: 'PENDING' },
        data: { status: 'FAILED' },
      });
      return;
    }

    // PAID: pastikan nominal sama dengan tagihan.
    if (Math.round(Number(payload.gross_amount)) !== m.price) {
      this.log.error(`Nominal ${payload.gross_amount} != tagihan ${m.price} untuk ${m.orderId}`);
      return;
    }
    // Perpanjang dari tanggal berakhir bila masih punya membership aktif di gym yang sama.
    const current = await this.findActiveForGym(m.userId, m.gymId);
    const start = current ? current.endDate : new Date();
    const end = new Date(start.getTime() + m.plan.durationDays * DAY_MS);
    // updateMany + syarat status PENDING = hanya satu proses (webhook/cek status) yang menang.
    await this.prisma.gymMembership.updateMany({
      where: { id: m.id, status: 'PENDING' },
      data: { status: 'ACTIVE', startDate: start, endDate: end, paidAt: new Date() },
    });
  }

  private async failStalePending(membershipId: string) {
    await this.prisma.gymMembership.updateMany({
      where: {
        id: membershipId,
        status: 'PENDING',
        createdAt: { lt: new Date(Date.now() - (PAY_WINDOW_MIN + 10) * MIN_MS) },
      },
      data: { status: 'FAILED' },
    });
  }

  async findMine(userId: string) {
    await this.expireOld(userId);
    const list = await this.prisma.gymMembership.findMany({
      where: { userId, status: { in: PAID_STATUSES } },
      include: { gym: true, plan: true },
      orderBy: { startDate: 'desc' },
    });
    return list.map((m) => this.withRemaining(m));
  }

  /** Membership aktif dengan masa berlaku terpanjang, atau null. */
  async findActive(userId: string) {
    await this.expireOld(userId);
    const active = await this.prisma.gymMembership.findFirst({
      where: { userId, status: 'ACTIVE', endDate: { gt: new Date() } },
      include: { gym: true, plan: true },
      orderBy: { endDate: 'desc' },
    });
    return active ? this.withRemaining(active) : null;
  }

  async hasActiveMembership(userId: string, gymId: string) {
    return (await this.findActiveForGym(userId, gymId)) !== null;
  }

  private findActiveForGym(userId: string, gymId: string) {
    return this.prisma.gymMembership.findFirst({
      where: { userId, gymId, status: 'ACTIVE', endDate: { gt: new Date() } },
      orderBy: { endDate: 'desc' },
    });
  }

  private async expireOld(userId: string) {
    await this.prisma.gymMembership.updateMany({
      where: { userId, status: 'ACTIVE', endDate: { lte: new Date() } },
      data: { status: 'EXPIRED' },
    });
  }

  private withRemaining<T extends { endDate: Date }>(m: T) {
    const remainingSeconds = Math.max(
      0,
      Math.floor((m.endDate.getTime() - Date.now()) / 1000),
    );
    return { ...m, remainingSeconds };
  }
}
