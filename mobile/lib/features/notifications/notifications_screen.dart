import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/sakuga.dart';
import '../activity/activity.dart';
import 'notification_store.dart';

/// Lonceng di Beranda: bergoyang berkala dan menampilkan jumlah yang belum dibaca.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))
    ..repeat();
  final _store = NotificationStore.instance;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
    _store.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_store, _c]),
      builder: (context, _) {
        final unread = _store.unread;
        // goyang cepat di awal siklus, lalu diam (gaya animasi "snap").
        final t = (_c.value / 0.18).clamp(0.0, 1.0);
        final angle = unread > 0 ? math.sin(t * math.pi * 4) * 0.35 * (1 - t) : 0.0;
        return Pressable(
          onTap: _open,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Transform.rotate(
                    angle: angle,
                    child: Icon(
                      unread > 0
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (unread > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.lime,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.black, width: 1.5),
                      ),
                      child: Text(
                        unread > 9 ? '9+' : '$unread',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _store = NotificationStore.instance;
  DateTime? _seenBefore; // batas "baru" selama layar ini terbuka

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _store.refresh();
    if (!mounted) return;
    setState(() => _seenBefore = _store.seenAt);
    await _store.markAllSeen();
  }

  bool _isNew(ActivityItem e) => _seenBefore == null || e.at.isAfter(_seenBefore!);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const SakugaHeader(
            title: 'Notifikasi',
            subtitle: 'Booking, sesi latihan, dan membership',
            icon: Icons.notifications_rounded,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: AnimatedBuilder(animation: _store, builder: (context, _) => _list()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list() {
    final items = _store.items;
    if (_store.loading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Colors.black));
    }
    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 90),
          Icon(
            _store.error == null ? Icons.notifications_off_outlined : Icons.cloud_off_rounded,
            size: 56,
            color: Colors.black26,
          ),
          const SizedBox(height: 12),
          Text(
            _store.error ?? 'Belum ada notifikasi',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tarik ke bawah untuk memuat ulang',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 12.5),
          ),
        ],
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      itemCount: items.length,
      itemBuilder: (context, i) => SakugaEntrance(
        index: math.min(i, 6),
        child: _tile(items[i]),
      ),
    );
  }

  Widget _tile(ActivityItem e) {
    final isNew = _isNew(e);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isNew ? AppColors.limeSoft : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isNew ? AppColors.limeDark : AppColors.line, width: 1.4),
        boxShadow: softShadow(0.05),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: isNew ? 6 : 0,
              decoration: const BoxDecoration(
                color: AppColors.lime,
                borderRadius: BorderRadius.horizontal(left: Radius.circular(8)),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(e.icon, color: AppColors.lime, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  e.title,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                                ),
                              ),
                              if (isNew)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  color: Colors.black,
                                  child: const Text(
                                    'BARU',
                                    style: TextStyle(
                                      color: AppColors.lime,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(e.subtitle,
                              style: const TextStyle(color: Colors.black54, fontSize: 13)),
                          const SizedBox(height: 6),
                          Text(
                            formatActivityTime(e.at),
                            style: const TextStyle(color: Colors.grey, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
