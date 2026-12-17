import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/async_builder.dart';
import '../../shared/widgets/empty_state.dart';
import '../training_sessions/pt_session_report_screen.dart';
import 'booking_repository.dart';
import 'booking.dart';
import 'booking_status_chip.dart';
import 'goal_chip.dart';

class PtSessionManagementScreen extends StatelessWidget {
  const PtSessionManagementScreen({super.key});

  Future<void> _respond(
    BuildContext context,
    Booking booking,
    bool accept,
    VoidCallback reload,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await BookingRepository().respond(booking.id, accept: accept);
      messenger.showSnackBar(
        SnackBar(content: Text('Request sesi berhasil ${accept ? 'diterima' : 'ditolak'}!')),
      );
      reload();
    } catch (e) {
      // Mis. bentrok jadwal dengan sesi lain (409)
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  Future<void> _openReport(
    BuildContext context,
    Booking booking,
    VoidCallback reload,
  ) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => PtSessionReportScreen(booking: booking),
      ),
    );
    if (saved == true) reload();
  }

  @override
  Widget build(BuildContext context) {
    final repo = BookingRepository();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              const PageHeader(
                title: 'Sesi & Request',
                subtitle: 'Kelola permintaan dan sesi latihan',
              ),
              Expanded(
                child: AsyncBuilder<List<Booking>>(
                  loader: () => repo.forTrainer(),
                  builder: (context, all, reload) {
                    final requests = all
                        .where((b) => b.status == BookingStatus.pending)
                        .toList();
                    final active = all
                        .where((b) => b.status == BookingStatus.accepted)
                        .toList();

                    return Column(
                      children: [
                        _tabBar(requests.length, active.length),
                        Expanded(
                          child: TabBarView(
                            children: [
                              _list(
                                requests,
                                const EmptyState(
                                  icon: Icons.mark_email_read_outlined,
                                  title: 'Tidak ada request baru',
                                ),
                                (b) => _requestCard(context, b, reload),
                                reload,
                              ),
                              _list(
                                active,
                                const EmptyState(
                                  icon: Icons.event_available_outlined,
                                  title: 'Belum ada sesi aktif',
                                ),
                                (b) => _activeCard(context, b, reload),
                                reload,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tab model pil: tab aktif berwarna lime, ada jumlah di tiap tab.
  Widget _tabBar(int requests, int active) {
    return Container(
      margin: const EdgeInsets.fromLTRB(22, 16, 22, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(16),
      ),
      child: TabBar(
        indicator: BoxDecoration(
          color: AppColors.lime,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: AppColors.lime.withValues(alpha: 0.45),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.black,
        unselectedLabelColor: Colors.black54,
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
        splashBorderRadius: BorderRadius.circular(12),
        tabs: [
          Tab(height: 40, text: 'Request Masuk ($requests)'),
          Tab(height: 40, text: 'Sesi Aktif ($active)'),
        ],
      ),
    );
  }

  Widget _list(
    List<Booking> items,
    Widget empty,
    Widget Function(Booking) card,
    VoidCallback reload,
  ) {
    if (items.isEmpty) return empty;
    return RefreshIndicator(
      onRefresh: () async => reload(),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
        itemCount: items.length,
        itemBuilder: (context, index) =>
            FadeSlideIn(index: index, child: card(items[index])),
      ),
    );
  }

  BoxDecoration get _cardDecoration => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: AppColors.line),
    boxShadow: softShadow(),
  );

  Widget _avatar(String name) {
    return Container(
      width: 46,
      height: 46,
      decoration: const BoxDecoration(color: AppColors.lime, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Colors.black),
      ),
    );
  }

  Widget _timeRow(Booking b) {
    return Row(
      children: [
        const Icon(Icons.schedule, size: 14, color: Colors.grey),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            formatSessionTime(b.scheduledAt, b.durationMin),
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
          ),
        ),
      ],
    );
  }

  Widget _requestCard(BuildContext context, Booking b, VoidCallback reload) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(b.clientName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.clientName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 3),
                    _timeRow(b),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: GoalChip(goalType: b.goalType)),
          if (b.customGoal.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Tujuan: ${b.customGoal}',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ],
          if (b.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(b.note, style: const TextStyle(color: Colors.grey, fontSize: 12.5)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.redAccent),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _respond(context, b, false, reload),
                    child: const Text('Tolak', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lime,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _respond(context, b, true, reload),
                    child: const Text('Terima', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _activeCard(BuildContext context, Booking b, VoidCallback reload) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(b.clientName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.clientName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 3),
                    _timeRow(b),
                  ],
                ),
              ),
              BookingStatusChip(status: b.status),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              // Wajib mengisi Laporan Sesi sebelum ditandai Selesai (FR-PT13)
              onPressed: () => _openReport(context, b, reload),
              icon: const Icon(Icons.task_alt, size: 18, color: AppColors.lime),
              label: const Text('Isi Laporan & Tandai Selesai',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}
