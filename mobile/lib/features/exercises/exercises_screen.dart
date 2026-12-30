import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../shared/widgets/mascot.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/sakuga.dart';
import '../../shared/widgets/app_error_view.dart';
import '../../shared/widgets/app_loading.dart';
import '../../shared/widgets/empty_state.dart';
import '../motion/motion_screen.dart';
import '../workout_plans/workout_plan_repository.dart';
import '../workout_plans/workout_plan.dart';
import '../workout_plans/workout_tile.dart';

/// Program latihan MEMBER yang sedang login (baca saja + centang selesai).
/// Gerakan disusun oleh PT lewat "Profil Klien > Kelola Program Latihan".
///
/// [onBack] dipakai saat layar ini menjadi tab (kembali ke Beranda). Bila
/// dibuka lewat Navigator.push, tombol back memakai Navigator.pop.
class ExercisesScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const ExercisesScreen({super.key, this.onBack});

  @override
  State<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends State<ExercisesScreen> {
  final _repo = WorkoutPlanRepository();
  WorkoutPlan? _plan;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final plan = await _repo.mine();
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (silent) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(e))));
        return;
      }
      setState(() {
        _loading = false;
        _error = errorMessage(e);
      });
    }
  }

  Future<void> _toggle(WorkoutItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (item.doneToday) {
        await _repo.undoDone(item.id);
      } else {
        await _repo.markDone(item.id);
        messenger.showSnackBar(
          SnackBar(content: Text('${item.exercise} selesai! Tercatat di Progress.')),
        );
      }
      await _load(silent: true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  /// Buka kamera; bila semua set selesai terdeteksi, gerakan dicentang otomatis.
  Future<void> _detect(WorkoutItem item) async {
    final completed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => MotionScreen(item: item)),
    );
    if (completed == true && mounted && !item.doneToday) {
      await _toggle(item);
    }
  }

  void _back() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else {
      Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showBack = widget.onBack != null || Navigator.canPop(context);
    final items = _plan?.items ?? const <WorkoutItem>[];
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          _ProgramHeader(
            done: items.where((i) => i.doneToday).length,
            total: items.length,
            trainer: items.isEmpty ? '' : items.first.trainerName,
            onBack: showBack ? _back : null,
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const AppLoading();
    if (_error != null) return AppErrorView(message: _error!, onRetry: _load);

    final plan = _plan!;
    if (plan.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 80),
            EmptyState(
              icon: Icons.fitness_center,
              title: 'Belum ada program latihan',
              subtitle:
                  'Personal Trainer Anda belum merekomendasikan gerakan. Booking sesi dengan PT untuk mendapatkannya.',
            ),
          ],
        ),
      );
    }

    final byDay = plan.byDay;
    final trainer = plan.items.first.trainerName;

    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          for (final entry in byDay.entries) ...[
            SakugaSection(entry.key),
            for (final item in entry.value)
              SakugaEntrance(child: WorkoutTile(
                  item: item,
                  onToggleDone: () => _toggle(item),
                  onDetect: item.doneToday ? null : () => _detect(item),
                )),
            const SizedBox(height: 10),
          ],
          if (trainer.isNotEmpty)
            Text(
              'Disusun oleh $trainer. Tarik ke bawah untuk memuat pembaruan.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          const SizedBox(height: 18),
          const MascotTip(
            pose: MascotPose.flex,
            title: 'Kamu pasti bisa!',
            message: 'Selesaikan gerakan satu per satu. Cincin di atas penuh, tandanya kamu hebat hari ini.',
          ),
        ],
      ),
    );
  }
}

/// Header gelap dengan cincin progres; saat semua gerakan selesai cincin meledak ala sakuga.
class _ProgramHeader extends StatefulWidget {
  final int done;
  final int total;
  final String trainer;
  final VoidCallback? onBack;
  const _ProgramHeader({
    required this.done,
    required this.total,
    required this.trainer,
    required this.onBack,
  });

  @override
  State<_ProgramHeader> createState() => _ProgramHeaderState();
}

class _ProgramHeaderState extends State<_ProgramHeader> with SingleTickerProviderStateMixin {
  late final _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  bool get _complete => widget.total > 0 && widget.done == widget.total;

  @override
  void didUpdateWidget(covariant _ProgramHeader old) {
    super.didUpdateWidget(old);
    final wasComplete = old.total > 0 && old.done == old.total;
    if (_complete && !wasComplete) _burst.forward(from: 0);
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.total == 0 ? 0.0 : widget.done / widget.total;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0E0E0E), Color(0xFF2A2A2A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -50,
              top: -40,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.lime.withValues(alpha: 0.16),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 24, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 48,
                      child: widget.onBack == null
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                              tooltip: 'Kembali',
                              onPressed: widget.onBack,
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Program Latihan',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.total == 0
                                      ? 'Belum ada gerakan dari PT'
                                      : _complete
                                          ? 'Semua gerakan hari ini selesai!'
                                          : '${widget.done} dari ${widget.total} gerakan selesai hari ini',
                                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                                if (widget.trainer.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    color: Colors.white.withValues(alpha: 0.12),
                                    child: Text(
                                      'Disusun ${widget.trainer}',
                                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 84,
                            height: 84,
                            child: Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: SpeedLinesPainter(_burst, AppColors.lime, radius: 110),
                                  ),
                                ),
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: progress),
                                  duration: const Duration(milliseconds: 700),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, v, _) => CustomPaint(
                                    size: const Size(84, 84),
                                    painter: _RingPainter(v),
                                  ),
                                ),
                                _complete
                                    ? const Icon(Icons.check_rounded, color: AppColors.lime, size: 38)
                                    : Text(
                                        '${widget.done}/${widget.total}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 17,
                                        ),
                                      ),
                              ],
                            ),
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

class _RingPainter extends CustomPainter {
  final double value;
  _RingPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(5, 5) & Size(size.width - 10, size.height - 10);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.butt;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = Colors.white12);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      base..color = AppColors.lime,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value;
}
