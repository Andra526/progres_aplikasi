import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/async_builder.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/mascot.dart';
import '../../shared/widgets/network_thumb.dart';
import '../../shared/widgets/page_header.dart';
import '../bookings/goal_chip.dart';
import 'client_repository.dart';
import 'client_goal.dart';
import 'pt_client_detail_screen.dart';

/// Kartu klien (dipakai di Dashboard & tab Klien).
class PtClientCard extends StatelessWidget {
  final PtClient client;
  final VoidCallback? onChanged;
  const PtClientCard({super.key, required this.client, this.onChanged});

  Future<void> _open(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PtClientDetailScreen(client: client)),
    );
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final percent = (client.progress * 100).round();
    final subtitle = client.goal == null || client.goal!.description.isEmpty
        ? '${client.completedSessions}/${client.totalSessions} sesi selesai'
        : client.goal!.description;

    return Pressable(
      onTap: () => _open(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.line),
          boxShadow: softShadow(),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: NetworkThumb(
                url: client.photoUrl ?? '',
                width: 58,
                height: 58,
                fallbackIcon: Icons.person,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    client.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                  const SizedBox(height: 7),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GoalChip(goalType: client.goalType),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: client.progress),
                            duration: const Duration(milliseconds: 650),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) => LinearProgressIndicator(
                              value: v,
                              minHeight: 7,
                              backgroundColor: const Color(0xFFEFEFEF),
                              color: client.isActive ? AppColors.limeDark : Colors.green,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$percent%',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Tooltip(
              message: 'Kelola klien',
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.lime.withValues(alpha: 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(Icons.arrow_forward_rounded, size: 22, color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PtClientsTab extends StatefulWidget {
  const PtClientsTab({super.key});

  @override
  State<PtClientsTab> createState() => _PtClientsTabState();
}

class _PtClientsTabState extends State<PtClientsTab> {
  final _repo = ClientRepository();
  String _query = '';
  String _filter = 'Semua'; // Semua | Aktif | Selesai

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const PageHeader(
              title: 'Klien Saya',
              subtitle: 'Pantau perkembangan klien Anda',
              mascot: MascotPose.flex,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: softShadow(),
                ),
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Cari nama klien...',
                    prefixIcon: const Icon(Icons.search, color: Colors.grey),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Colors.black, width: 1.4),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                children: [
                  for (final label in const ['Semua', 'Aktif', 'Selesai'])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _filterPill(label),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: AsyncBuilder<List<PtClient>>(
                loader: _repo.mine,
                builder: (context, all, reload) {
                  final clients = all.where((c) {
                    final matchQuery = c.name.toLowerCase().contains(_query.toLowerCase());
                    final matchFilter =
                        _filter == 'Semua' ||
                        (_filter == 'Aktif' && c.isActive) ||
                        (_filter == 'Selesai' && !c.isActive);
                    return matchQuery && matchFilter;
                  }).toList();

                  final active = all.where((c) => c.isActive).length;
                  return RefreshIndicator(
                    onRefresh: () async => reload(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
                      children: [
                        FadeSlideIn(
                          child: _summaryCard(all.length, active, all.length - active),
                        ),
                        const SizedBox(height: 16),
                        if (clients.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 24),
                            child: EmptyState(
                              icon: Icons.group_outlined,
                              title: 'Klien tidak ditemukan.',
                              subtitle: 'Klien muncul setelah ada request sesi dari member.',
                            ),
                          )
                        else
                          for (var i = 0; i < clients.length; i++) ...[
                            FadeSlideIn(
                              index: i + 1,
                              child: PtClientCard(client: clients[i], onChanged: reload),
                            ),
                            const SizedBox(height: 12),
                          ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterPill(String label) {
    final selected = _filter == label;
    return GestureDetector(
      onTap: () => setState(() => _filter = label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.lime : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? AppColors.lime : Colors.grey.shade300),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.lime.withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            color: Colors.black87,
          ),
        ),
      ),
    );
  }

  /// Ringkasan hitam: total, aktif, selesai.
  Widget _summaryCard(int total, int active, int done) {
    Widget col(String value, String label, {bool lime = false}) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: lime ? AppColors.lime : Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ],
      ),
    );
    Widget divider() => Container(width: 1, height: 34, color: Colors.white24);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: blackCardDecoration(radius: 22),
      child: Row(
        children: [
          col('$total', 'Total Klien'),
          divider(),
          col('$active', 'Aktif', lime: true),
          divider(),
          col('$done', 'Selesai'),
        ],
      ),
    );
  }
}
