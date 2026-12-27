import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/ai_config.dart';
import '../../core/theme/app_colors.dart';
import '../workout_plans/workout_plan.dart';
import 'exercise_profile.dart';
import 'motion_session.dart';
import 'pose_models.dart';
import 'pose_source.dart';
import 'pose_source_factory.dart';

/// Layar deteksi gerakan. Mengembalikan true (lewat Navigator.pop) bila SEMUA
/// set gerakan sudah selesai, sehingga pemanggil bisa mencentangnya otomatis.
class MotionScreen extends StatefulWidget {
  final WorkoutItem item;
  const MotionScreen({super.key, required this.item});

  @override
  State<MotionScreen> createState() => _MotionScreenState();
}

class _MotionScreenState extends State<MotionScreen> {
  late final ExerciseProfile _profile = profileFor(widget.item.exercise);
  late final RepTarget _target = parseReps(widget.item.reps);
  late final MotionSession _session = MotionSession(
    profile: _profile,
    target: _target,
    totalSets: widget.item.sets.clamp(1, 20).toInt(),
    restSeconds: (widget.item.restSec ?? 60).clamp(0, 600).toInt(),
    expectedLabel: aiLabelFor(widget.item.exercise),
  );
  final Stopwatch _clock = Stopwatch()..start();

  PoseSource? _source;
  StreamSubscription<PoseFrame?>? _sub;
  Timer? _timer;
  bool _started = false;
  bool _closing = false;

  int get _now => _clock.elapsedMilliseconds;

  @override
  void initState() {
    super.initState();
    // Pengiriman frame ke AI mengandaikan HP tegak (potret).
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    if (_target.timed) return; // gerakan berbasis waktu: tidak bisa dihitung
    final source = createPoseSource(aiUrl: AiConfig.wsUrl);
    _source = source;
    source.status.addListener(_onStatus);
    source.mode.addListener(_onStatus);
    source.ai.addListener(_onAi);
    _sub = source.frames.listen((f) => _session.onFrame(f, _now));
    _session.addListener(_onSession);
    source.start();
  }

  void _onStatus() {
    final source = _source;
    if (source == null || !mounted) return;
    if (source.status.value == PoseStatus.ready && !_started) {
      _started = true;
      _session.start(_now);
      _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _session.tick(_now));
    }
    setState(() {});
  }

  void _onAi() {
    final r = _source?.ai.value;
    _session.setAi(r != null && r.status == 'ok' ? r.label : null, r?.confidence ?? 0);
  }

  void _onSession() {
    if (_session.finished && !_closing) {
      _closing = true;
      Future<void>.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) Navigator.of(context).pop(true);
      });
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]); // kembali ke potret
    _timer?.cancel();
    _sub?.cancel();
    _session.removeListener(_onSession);
    _source?.status.removeListener(_onStatus);
    _source?.mode.removeListener(_onStatus);
    _source?.ai.removeListener(_onAi);
    _source?.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0B),
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(child: _target.timed ? _timedNotice() : _stage()),
            if (!_target.timed) _bottomPanel(),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: 'Tutup',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          Expanded(
            child: Text(
              widget.item.exercise,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          Text(
            '${widget.item.sets} set × ${widget.item.reps}',
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _timedNotice() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.timer_outlined, color: AppColors.lime, size: 48),
            const SizedBox(height: 14),
            Text(
              'Gerakan berbasis waktu (${widget.item.reps}) belum bisa dihitung otomatis.\n'
              'Centang manual di daftar setelah selesai.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, height: 1.5),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.lime, foregroundColor: Colors.black),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ area kamera

  Widget _stage() {
    final source = _source!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              source.buildPreview(context),
              ValueListenableBuilder<PoseStatus>(
                valueListenable: source.status,
                builder: (_, st, _) {
                  if (st == PoseStatus.ready) {
                    return ListenableBuilder(listenable: _session, builder: (_, _) => _hud());
                  }
                  if (st == PoseStatus.error) return _errorBox(source.errorMessage ?? 'Kamera gagal.');
                  return _centerText('Menyiapkan kamera dan model deteksi…', loading: true);
                },
              ),
              Positioned(top: 10, right: 10, child: _modeBadge(source)),
            ],
          ),
        ),
      ),
    );
  }

  /// Lencana kecil: "AI • Squat 97%" (server AI) atau "Di perangkat".
  Widget _modeBadge(PoseSource source) {
    return ListenableBuilder(
      listenable: Listenable.merge([source.mode, source.ai]),
      builder: (_, _) {
        final isAi = source.mode.value == 'ai';
        final r = source.ai.value;
        String text;
        if (!isAi) {
          text = 'Di perangkat';
        } else if (r != null && r.status == 'ok' && r.label != null) {
          text = 'AI • ${kAiLabelText[r.label] ?? r.label} ${(r.confidence * 100).round()}%';
        } else {
          text = switch (r?.status) {
            'no_person' => 'AI • badan belum terlihat',
            'idle' => 'AI • belum ada gerakan',
            'uncertain' => 'AI • gerakan belum dikenali',
            _ => 'AI • mengumpulkan data…',
          };
        }
        return Tooltip(
          message: source.modeNote ?? (isAi ? 'Terhubung ke server AI' : 'Deteksi di perangkat'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isAi ? AppColors.lime : Colors.white24),
            ),
            child: Text(
              text,
              style: TextStyle(
                color: isAi ? AppColors.lime : Colors.white70,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _errorBox(String message) {
    return Container(
      color: Colors.black87,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.videocam_off_outlined, color: Colors.redAccent, size: 44),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, height: 1.5)),
        ],
      ),
    );
  }

  Widget _centerText(String text, {bool loading = false}) {
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading) ...[
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime),
            ),
            const SizedBox(height: 14),
          ],
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, height: 1.5)),
        ],
      ),
    );
  }

  Widget _hud() {
    final s = _session;
    switch (s.phase) {
      case SessionPhase.countdown:
        return Container(
          color: Colors.black45,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${s.secondsLeft}',
                style: const TextStyle(color: AppColors.lime, fontSize: 96, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 30),
                child: Text(
                  'Bersiap. Berdiri / posisikan badan dari samping dan pastikan seluruh badan masuk layar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, height: 1.4),
                ),
              ),
            ],
          ),
        );
      case SessionPhase.rest:
        return Container(
          color: Colors.black54,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Istirahat', style: TextStyle(color: Colors.white70, fontSize: 16)),
              Text(
                '${s.secondsLeft}',
                style: const TextStyle(color: AppColors.lime, fontSize: 80, fontWeight: FontWeight.w800),
              ),
              Text(
                'Set ${s.currentSet} selesai. Berikutnya set ${s.currentSet + 1} dari ${s.totalSets}.',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        );
      case SessionPhase.finished:
        return Container(
          color: Colors.black54,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.check_circle, color: AppColors.lime, size: 84),
              SizedBox(height: 10),
              Text('Gerakan selesai!', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              SizedBox(height: 4),
              Text('Otomatis tercentang di Program Latihan.', style: TextStyle(color: Colors.white70)),
            ],
          ),
        );
      case SessionPhase.active:
        return Stack(
          children: [
            Positioned(
              top: 14,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${s.reps}',
                          style: const TextStyle(color: AppColors.lime, fontSize: 48, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          ' / ${_target.max} rep',
                          style: const TextStyle(color: Colors.white70, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Set ${s.currentSet} dari ${s.totalSets}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            if (s.aiMismatch)
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade700.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'AI mengenali ${kAiLabelText[s.aiLabel] ?? s.aiLabel}, bukan ${kAiLabelText[s.expectedLabel] ?? s.expectedLabel}. '
                    'Repetisi tidak dihitung sampai gerakannya sesuai.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.35),
                  ),
                ),
              )
            else if (!s.bodyVisible)
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade800.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    'Tubuh belum terlihat jelas. Mundur sedikit dan pastikan bahu, siku, dan pinggul masuk layar.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 13, height: 1.35),
                  ),
                ),
              ),
          ],
        );
    }
  }

  // ------------------------------------------------------------ panel bawah

  Widget _bottomPanel() {
    return ListenableBuilder(
      listenable: _session,
      builder: (_, _) {
        final s = _session;
        final angle = s.angle;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= s.totalSets; i++)
                    Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (i < s.currentSet || s.finished) ? AppColors.lime : Colors.transparent,
                        border: Border.all(
                          color: (i <= s.currentSet || s.finished) ? AppColors.lime : Colors.white24,
                          width: 2,
                        ),
                      ),
                      child: (i < s.currentSet || s.finished)
                          ? const Icon(Icons.check, size: 15, color: Colors.black)
                          : Text(
                              '$i',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: i == s.currentSet ? AppColors.lime : Colors.white38,
                              ),
                            ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                angle == null
                    ? 'Mengamati ${_profile.label}…'
                    : 'Mengamati ${_profile.label}: ${angle.round()}°  (tekuk ≤ ${_profile.lo.round()}°, lurus ≥ ${_profile.hi.round()}°)',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white38, fontSize: 11.5),
              ),
              if (_profile.generic)
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Text(
                    'Nama gerakan tidak dikenali, memakai perkiraan sudut siku.',
                    style: TextStyle(color: Colors.white38, fontSize: 11.5),
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: s.phase == SessionPhase.rest
                    ? FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.lime,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => s.skipRest(_now),
                        child: const Text('Lewati istirahat', style: TextStyle(fontWeight: FontWeight.bold)),
                      )
                    : OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white30),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: s.phase == SessionPhase.active ? () => s.finishSetManually(_now) : null,
                        child: const Text('Selesai set (manual)'),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
