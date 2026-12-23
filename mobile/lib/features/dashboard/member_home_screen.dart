import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/app_error_view.dart';
import '../../shared/widgets/app_loading.dart';
import '../activity/activity_repository.dart';
import '../activity/activity.dart';
import '../activity/activity_tile.dart';
import '../activity/progress_screen.dart';
import '../authentication/session_controller.dart';
import '../session_packages/session_package_repository.dart';
import '../session_packages/session_package.dart';
import '../session_packages/session_quota_card.dart';
import '../bookings/my_bookings_screen.dart';
import '../chatbot/chatbot_screen.dart';
import '../exercises/exercises_screen.dart';
import '../gym_selection/gym_repository.dart';
import '../gym_selection/gym.dart';
import '../meal_plans/nutrition_plan_screen.dart';
import '../memberships/membership_repository.dart';
import '../notifications/notification_store.dart';
import '../notifications/notifications_screen.dart';
import '../../shared/widgets/user_avatar.dart';
import '../memberships/membership.dart';
import '../memberships/payment_dialog.dart';
import '../personal_trainers/trainer_list_screen.dart';

class MemberHomeScreen extends StatefulWidget {
  const MemberHomeScreen({super.key});

  @override
  State<MemberHomeScreen> createState() => _MemberHomeScreenState();
}

class _MemberHomeScreenState extends State<MemberHomeScreen> {
  final _gymRepo = GymRepository();
  final _membershipRepo = MembershipRepository();
  final _activityRepo = ActivityRepository();
  final _packageRepo = SessionPackageRepository();
  List<SessionPackage> _packages = [];

  List<Gym> _gyms = [];
  Gym? _selected;
  Membership? _active;
  List<ActivityItem> _activities = [];
  bool _loading = true;
  String? _error;

  // Hitung mundur membership
  Timer? _timer;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      unawaited(NotificationStore.instance.refresh());
      final gyms = await _gymRepo.list();
      final active = await _membershipRepo.active();
      // Log aktivitas bersifat pelengkap: bila gagal, Beranda tetap tampil.
      List<ActivityItem> activities = [];
      try {
        activities = (await _activityRepo.mine()).items.take(5).toList();
      } catch (_) {}
      List<SessionPackage> packages = [];
      try {
        packages = await _packageRepo.mine();
      } catch (_) {}
      if (!mounted) return;

      Gym? selected;
      final keepId = _selected?.id ?? active?.gymId;
      if (keepId != null) {
        for (final g in gyms) {
          if (g.id == keepId) selected = g;
        }
      }
      selected ??= gyms.isNotEmpty ? gyms.first : null;

      setState(() {
        _gyms = gyms;
        _selected = selected;
        _active = active;
        _activities = activities;
        _packages = packages;
        _remainingSeconds = active?.remainingSeconds ?? 0;
        _loading = false;
      });
      _startCountdown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorMessage(e);
      });
    }
  }

  void _startCountdown() {
    _timer?.cancel();
    if (_active == null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        _load(); // masa aktif habis -> muat ulang status
      }
    });
  }

  Future<void> _pay(GymPlan plan) async {
    final gym = _selected;
    if (gym == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showPaymentDialog(context, plan: plan, gymName: gym.name);
    if (!ok) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Pembayaran berhasil! Membership ${plan.name} aktif.')),
    );
    if (mounted) _load();
  }

  /// Ketuk tagihan "menunggu" di Aktivitas Terbaru -> lanjutkan pembayaran.
  Future<void> _resumePayment(ActivityItem item) async {
    final info = item.payment;
    if (info == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showResumePaymentDialog(context, info);
    if (ok) {
      messenger.showSnackBar(
        SnackBar(content: Text('Pembayaran berhasil! Membership ${info.planName} aktif.')),
      );
    }
    if (mounted) _load();
  }

  void _soon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature akan hadir di pembaruan berikutnya.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: AppLoading());
    if (_error != null) {
      return Scaffold(body: AppErrorView(message: _error!, onRetry: _load));
    }

    final hasMembership = _active != null;
    final sections = <Widget>[
      _header(),
      const SizedBox(height: 16),
      _gymPicker(),
      const SizedBox(height: 16),
      if (!hasMembership) ...[_planTiles(), const SizedBox(height: 16)],
      if (hasMembership) ...[_quotaBox(), const SizedBox(height: 16)],
      _menuTiles(),
      const SizedBox(height: 12),
      _extraTiles(),
      const SizedBox(height: 16),
      if (!hasMembership) ...[_quotaBox(), const SizedBox(height: 16)],
      _activityBox(),
      if (hasMembership) ...[
        const SizedBox(height: 16),
        _activeMembershipCard(_active!),
        const SizedBox(height: 20),
        _planTiles(),
      ],
      const SizedBox(height: 12),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < sections.length; i++)
                  // Hanya bagian utama yang dianimasikan (spacer dilewati).
                  sections[i] is SizedBox
                      ? sections[i]
                      : FadeSlideIn(index: i ~/ 2, child: sections[i]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- header

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  Widget _header() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0E0E0E), Color(0xFF2A2A2A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: -46,
              bottom: -60,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.lime.withValues(alpha: 0.14),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: session,
              builder: (context, child) {
                final user = session.user;
                final name = firstName(user?.name ?? '');
                return Row(
                  children: [
                    UserAvatar(
                      photoUrl: user?.photoUrl,
                      name: user?.name ?? '',
                      size: 54,
                      radius: 14,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting().toUpperCase(),
                            style: const TextStyle(
                              color: AppColors.lime,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            name.isEmpty ? 'Halo' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Semangat latihan hari ini!',
                            style: TextStyle(color: Colors.white60, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const NotificationBell(),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _gymPicker() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
        boxShadow: softShadow(),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_on, color: AppColors.purple, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selected?.id,
                isExpanded: true,
                hint: const Text('Belum ada cabang'),
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.black54),
                items: _gyms
                    .map(
                      (g) => DropdownMenuItem<String>(
                        value: g.id,
                        child: Text(
                          g.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (String? id) {
                  if (id == null) return;
                  setState(() {
                    _selected = _gyms.firstWhere((g) => g.id == id);
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- tiles

  Widget _menuTiles() {
    return Row(
      children: [
        _tile(
          Icons.fitness_center,
          'Program\nLatihan',
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ExercisesScreen()),
          ),
        ),
        const SizedBox(width: 10),
        _tile(
          Icons.restaurant_menu,
          'Pola\nMakan',
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const NutritionPlanScreen()),
          ),
        ),
        const SizedBox(width: 10),
        _tile(Icons.person_add_alt_1, 'Pilih\nPT', () {
          final gym = _selected;
          if (gym == null) {
            _soon('Daftar PT');
            return;
          }
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TrainerListScreen(gymId: gym.id, gymName: gym.name),
            ),
          );
        }),
        const SizedBox(width: 10),
        _tile(
          Icons.event_note,
          'Sesi\nSaya',
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const MyBookingsScreen()),
          ),
        ),
      ],
    );
  }

  /// Tile kotak: ikon hitam di kotak lime, label di bawah.
  Widget _tile(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
            boxShadow: softShadow(),
          ),
          child: Column(
            children: [
              _limeIcon(icon),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _limeIcon(IconData icon, {double size = 46}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: AppColors.lime.withValues(alpha: 0.45),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.black, size: size * 0.5),
    );
  }

  Widget _extraTiles() {
    Widget wide(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
            boxShadow: softShadow(),
          ),
          child: Row(
            children: [
              _limeIcon(icon, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.2),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Row(
      children: [
        wide(
          Icons.bar_chart_rounded,
          'Progress',
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ProgressScreen()),
          ),
        ),
        const SizedBox(width: 10),
        wide(
          Icons.auto_awesome,
          'Tanya GymFit AI',
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ChatbotScreen()),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ membership

  /// Kartu hitam: HANYA status dan waktu mundur membership aktif.
  Widget _activeMembershipCard(Membership m) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: blackCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified, color: AppColors.lime, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Status Membership Aktif',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  m.planName,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(m.gymName, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 16),
          const Text('Waktu Berakhir:', style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            formatCountdown(_remainingSeconds),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  /// Daftar harga paket (tile ikon + tombol, gaya mirip "Sesi Saya").
  /// Dipakai untuk akun yang sudah maupun belum punya membership.
  Widget _planTiles() {
    final plans = [...(_selected?.plans ?? <GymPlan>[])]
      ..sort((a, b) => a.durationDays.compareTo(b.durationDays));
    if (plans.isEmpty) return const SizedBox.shrink();
    final shown = plans.take(3).toList();

    IconData iconFor(GymPlan p) => p.durationDays >= 300
        ? Icons.workspace_premium
        : p.durationDays >= 28
        ? Icons.calendar_month
        : Icons.today;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Paket Membership',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: shown[i].isPopular ? AppColors.lime : AppColors.line,
                      width: shown[i].isPopular ? 2 : 1,
                    ),
                    boxShadow: softShadow(),
                  ),
                  child: Column(
                    children: [
                      _limeIcon(iconFor(shown[i])),
                      const SizedBox(height: 10),
                      Text(
                        shown[i].name,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatRupiah(shown[i].price),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        shown[i].periodLabel,
                        style: const TextStyle(color: Colors.grey, fontSize: 10.5),
                      ),
                      const SizedBox(height: 10),
                      Pressable(
                        onTap: () => _pay(shown[i]),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: shown[i].isPopular ? AppColors.lime : Colors.black,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Pilih',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: shown[i].isPopular ? Colors.black : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        )),
      ],
    );
  }

  // --------------------------------------------------------- kuota/aktivitas

  Widget _quotaBox() {
    if (_packages.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: const Row(
          children: [
            Icon(Icons.event_available, size: 18, color: Colors.black87),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Booking PT dan dapatkan paket 8 sesi latihan.',
                style: TextStyle(fontSize: 12.5, color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < _packages.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          SessionQuotaCard(pkg: _packages[i], compact: true),
        ],
      ],
    );
  }

  Widget _activityBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
        boxShadow: softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Aktivitas Terbaru',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              if (_activities.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ProgressScreen()),
                  ),
                  child: const Text(
                    'Lihat semua',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          if (_activities.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 12),
              child: Text(
                'Belum ada aktivitas. Beli membership, booking PT, atau mulai latihan — riwayatnya muncul di sini.',
                style: TextStyle(color: Colors.grey, fontSize: 12.5, height: 1.4),
              ),
            )
          else
            for (var i = 0; i < _activities.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.line),
              ActivityTile(
                item: _activities[i],
                onTap: _activities[i].isPendingPayment
                    ? () => _resumePayment(_activities[i])
                    : null,
              ),
            ],
        ],
      ),
    );
  }
}
