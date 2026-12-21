import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/error_message.dart';
import '../activity/activity.dart';
import '../activity/activity_repository.dart';
import '../authentication/session_controller.dart';

/// Notifikasi member = pembaruan booking, sesi latihan, dan membership dari
/// log aktivitas server. Status "sudah dibaca" disimpan per akun di perangkat.
class NotificationStore extends ChangeNotifier {
  NotificationStore._();
  static final NotificationStore instance = NotificationStore._();

  final _repo = ActivityRepository();
  List<ActivityItem> items = [];
  DateTime? seenAt;
  bool loading = false;
  String? error;

  int get unread =>
      items.where((e) => seenAt == null || e.at.isAfter(seenAt!)).length;

  String get _key => 'notif_seen_ms_${session.user?.id ?? ''}';

  Future<void> refresh() async {
    await Future<void>.value();
    loading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_key);
      seenAt = ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
      final log = await _repo.mine();
      items = log.items.where((e) => e.type != 'WORKOUT').toList();
      error = null;
    } catch (e) {
      error = errorMessage(e);
    }
    loading = false;
    notifyListeners();
  }

  /// Tandai semua notifikasi yang ada sebagai sudah dibaca.
  Future<void> markAllSeen() async {
    if (items.isEmpty) return;
    seenAt = items.first.at;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, seenAt!.millisecondsSinceEpoch);
    } catch (_) {}
  }
}
