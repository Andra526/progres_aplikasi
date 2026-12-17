import 'package:flutter/foundation.dart';

import 'exercise_profile.dart';
import 'pose_models.dart';
import 'rep_counter.dart';

enum SessionPhase { countdown, active, rest, finished }

/// Alur satu gerakan: hitung mundur -> set 1 -> istirahat -> set 2 ... -> selesai.
///
/// Murni logika (tanpa timer / kamera) supaya mudah diuji: layar memanggil
/// [tick] berkala dan [onFrame] untuk tiap bingkai pose, keduanya dengan
/// waktu [nowMs] dalam milidetik.
class MotionSession extends ChangeNotifier {
  MotionSession({
    required this.profile,
    required this.target,
    required this.totalSets,
    required this.restSeconds,
    this.expectedLabel,
    this.countdownSeconds = 3,
    this.idleFinishMs = 5000,
  }) : counter = RepCounter(profile);

  final ExerciseProfile profile;
  final RepTarget target;
  final int totalSets;
  final int restSeconds;
  final int countdownSeconds;

  /// Bila repetisi sudah mencapai batas bawah lalu tubuh diam selama ini,
  /// set dianggap selesai.
  final int idleFinishMs;

  final RepCounter counter;

  /// Kelas model AI yang seharusnya terlihat (mis. 'squat'); null = tidak dicek.
  final String? expectedLabel;

  /// Gerakan yang dikenali AI saat ini (hanya bila yakin), null = belum/tidak tahu.
  String? aiLabel;
  double aiConfidence = 0;

  /// true bila AI yakin gerakannya BUKAN yang ditugaskan. Selama ini repetisi
  /// tidak dihitung (kasus "belum yakin / diam / mengumpulkan data" tetap dihitung).
  bool get aiMismatch => expectedLabel != null && aiLabel != null && aiLabel != expectedLabel;

  SessionPhase phase = SessionPhase.countdown;
  int currentSet = 1;

  /// Repetisi pada set yang sedang berjalan.
  int reps = 0;

  /// Sisa detik untuk hitung mundur / istirahat.
  int secondsLeft = 0;

  int _phaseStartMs = 0;
  int _lastRepMs = 0;

  /// Diisi dari hasil AI: [label] hanya diteruskan bila status 'ok'.
  void setAi(String? label, double confidence) {
    aiLabel = label;
    aiConfidence = confidence;
    notifyListeners();
  }

  bool get bodyVisible => counter.bodyVisible;
  double? get angle => counter.angle;
  bool get finished => phase == SessionPhase.finished;

  void start(int nowMs) {
    phase = SessionPhase.countdown;
    currentSet = 1;
    reps = 0;
    _phaseStartMs = nowMs;
    secondsLeft = countdownSeconds;
    counter.reset();
    notifyListeners();
  }

  /// Dipanggil tiap ada bingkai pose baru (null = tubuh tidak terdeteksi).
  void onFrame(PoseFrame? frame, int nowMs) {
    final gotRep = counter.update(frame, nowMs: nowMs);
    if (phase == SessionPhase.active && gotRep && !aiMismatch) {
      reps++;
      _lastRepMs = nowMs;
      if (reps >= target.max) _completeSet(nowMs);
    }
    notifyListeners();
  }

  /// Dipanggil berkala (mis. 4x per detik).
  void tick(int nowMs) {
    switch (phase) {
      case SessionPhase.countdown:
        final left = countdownSeconds * 1000 - (nowMs - _phaseStartMs);
        secondsLeft = left <= 0 ? 0 : (left / 1000).ceil();
        if (left <= 0) _beginSet(nowMs);
      case SessionPhase.active:
        if (reps >= target.min && nowMs - _lastRepMs >= idleFinishMs) {
          _completeSet(nowMs);
        }
      case SessionPhase.rest:
        final left = restSeconds * 1000 - (nowMs - _phaseStartMs);
        secondsLeft = left <= 0 ? 0 : (left / 1000).ceil();
        if (left <= 0) _beginSet(nowMs);
      case SessionPhase.finished:
        break;
    }
    notifyListeners();
  }

  /// Tombol "Selesai set" (mis. kamera kurang jelas).
  void finishSetManually(int nowMs) {
    if (phase != SessionPhase.active) return;
    _completeSet(nowMs);
    notifyListeners();
  }

  /// Tombol "Lewati istirahat".
  void skipRest(int nowMs) {
    if (phase != SessionPhase.rest) return;
    _beginSet(nowMs);
    notifyListeners();
  }

  void _beginSet(int nowMs) {
    if (phase == SessionPhase.rest) currentSet++;
    phase = SessionPhase.active;
    reps = 0;
    _lastRepMs = nowMs;
    _phaseStartMs = nowMs;
    counter.reset();
  }

  void _completeSet(int nowMs) {
    if (currentSet >= totalSets) {
      phase = SessionPhase.finished;
      return;
    }
    phase = SessionPhase.rest;
    _phaseStartMs = nowMs;
    secondsLeft = restSeconds;
    if (restSeconds <= 0) _beginSet(nowMs);
  }
}
