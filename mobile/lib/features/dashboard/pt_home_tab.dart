import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/action_button.dart';
import '../../shared/widgets/async_builder.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/mascot.dart';
import '../authentication/session_controller.dart';
import '../bookings/booking.dart';
import '../client_goals/client_goal.dart';
import '../client_goals/client_repository.dart';
import '../client_goals/pt_clients_tab.dart';
import '../personal_trainers/trainer.dart';
import '../personal_trainers/trainer_repository.dart';

/// Urutan tab pada PtDashboardScreen (dipakai untuk berpindah dari kartu/tombol).
const int _tabKlien = 1;
const int _tabSesi = 2;
const int _tabJadwal = 3;
const int _tabProfil = 4;

class PtHomeTab extends StatelessWidget {
  final ValueChanged<int> onNavigate;
  const PtHomeTab({super.key, required this.onNavigate});

  Future<(PtDashboard, List<PtClient>)> _load() async {
    final dashboard = await TrainerRepository().dashboard();
    final clients = await ClientRepository().mine();
    return (dashboard, clients);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: AsyncBuilder<(PtDashboard, List<PtClient>)>(
          loader: _load,
          builder: (context, data, reload) {
            final dashboard = data.$1;
            final activeClients = data.$2.where((c) => c.isActive).take(3).toList();

            return RefreshIndicator(
              onRefresh: () async => reload(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: FadeSlideIn(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _hero(dashboard),
                      const SizedBox(height: 18),
                      _stats(dashboard),
                      const SizedBox(height: 22),
                      _nextSession(dashboard.nextSession),
                      const SizedBox(height: 24),
                      _clientsHeader(),
                      const SizedBox(height: 10),
                      if (activeClients.isEmpty) _emptyClients(),
                      for (final client in activeClients) ...[
                        PtClientCard(client: client, onChanged: reload),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 14),
                      const MascotTip(
                        pose: MascotPose.flex,
                        title: 'Semangat, Coach!',
                        message:
                            'Isi laporan sesi setelah latihan selesai supaya klien bisa melihat progresnya.',
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Kartu sapaan hitam: nama, cabang, lencana, dan maskot pamer otot.
  Widget _hero(PtDashboard dashboard) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 142),
      decoration: blackCardDecoration(radius: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -34,
              top: -34,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.lime.withValues(alpha: 0.13),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 128, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.lime,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_rounded, size: 13, color: Colors.black),
                        SizedBox(width: 4),
                        Text(
                          'Personal Trainer',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.black),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AnimatedBuilder(
                    animation: session,
                    builder: (context, child) => Text(
                      'Halo, ${session.user?.name ?? dashboard.trainer.name}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded, size: 14, color: AppColors.lime),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          dashboard.trainer.gymName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Positioned(
              right: 10,
              bottom: 0,
              child: Mascot(pose: MascotPose.flex, height: 118, bob: true),
            ),
          ],
        ),
      ),
    );
  }

  /// Empat kartu statistik; tiap kartu bisa diketuk menuju tab terkait.
  Widget _stats(PtDashboard d) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _statCard('Klien Aktif', '${d.activeClients} Orang', Icons.group_rounded, () => onNavigate(_tabKlien)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statCard(
                'Request Menunggu',
                '${d.pendingRequests} Request',
                Icons.mark_email_unread_rounded,
                () => onNavigate(_tabSesi),
                highlight: d.pendingRequests > 0,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _statCard('Sesi Hari Ini', '${d.todaySessions} Sesi', Icons.alarm_rounded, () => onNavigate(_tabJadwal)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statCard('Rating', '${d.rating} / 5', Icons.star_rounded, () => onNavigate(_tabProfil)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statCard(String title, String value, IconData icon, VoidCallback onTap, {bool highlight = false}) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: highlight ? AppColors.lime : AppColors.line, width: highlight ? 2 : 1),
          boxShadow: softShadow(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.lime.withValues(alpha: 0.45),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.black, size: 22),
                ),
                Icon(Icons.arrow_outward_rounded, size: 18, color: Colors.grey.shade400),
              ],
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  /// Banner sesi terdekat; bila kosong, maskot minum menemani.
  Widget _nextSession(Booking? next) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: blackCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.schedule_rounded, color: AppColors.lime, size: 16),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Sesi Latihan Terdekat',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      next == null ? 'Belum ada sesi terjadwal' : next.clientName,
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      next == null
                          ? 'Terima request dari klien untuk mengisi jadwal.'
                          : formatSessionTime(next.scheduledAt, next.durationMin),
                      style: const TextStyle(color: Colors.white54, fontSize: 12, height: 1.35),
                    ),
                  ],
                ),
              ),
              if (next == null) ...[
                const SizedBox(width: 8),
                const Mascot(pose: MascotPose.minum, height: 86, bob: true),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ActionButton(
                  // Menu & nutrisi selalu per klien: pilih klien dulu.
                  onTap: () => onNavigate(_tabKlien),
                  label: 'Menu Klien',
                  icon: Icons.groups_rounded,
                  tone: ActionTone.lime,
                  height: 44,
                  fontSize: 12.5,
                  horizontalPadding: 10,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ActionButton(
                  onTap: () => onNavigate(_tabSesi),
                  label: 'Lihat Sesi',
                  icon: Icons.event_note_rounded,
                  tone: ActionTone.ghost,
                  height: 44,
                  fontSize: 12.5,
                  horizontalPadding: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _clientsHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('Klien Bimbingan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ActionButton(
          onTap: () => onNavigate(_tabKlien),
          label: 'Lihat semua',
          icon: Icons.arrow_forward_rounded,
          iconAfter: true,
          tone: ActionTone.soft,
          expand: false,
          height: 36,
          fontSize: 12,
          horizontalPadding: 12,
        ),
      ],
    );
  }

  Widget _emptyClients() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: const EmptyState(
        title: 'Belum ada klien aktif',
        subtitle: 'Klien akan muncul di sini setelah kamu menerima request sesi dari member.',
        mascotHeight: 104,
      ),
    );
  }
}
