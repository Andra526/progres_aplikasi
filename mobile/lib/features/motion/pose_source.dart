import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'pose_models.dart';

enum PoseStatus { loading, ready, error }

/// Hasil pengenalan gerakan dari layanan AI (YOLO11-Pose + LSTM).
/// [status]: collecting | idle | no_person | uncertain | ok | bad_frame
class AiResult {
  final String status;
  final String? label; // squat | push_up | barbell_bicep_curl | shoulder_press
  final double confidence;
  const AiResult(this.status, this.label, this.confidence);
}

/// Nama gerakan yang dikenali model AI, untuk tampilan.
const Map<String, String> kAiLabelText = {
  'squat': 'Squat',
  'push_up': 'Push-up',
  'barbell_bicep_curl': 'Bicep Curl',
  'shoulder_press': 'Shoulder Press',
};

/// Sumber data pose dari kamera. Ada dua implementasi:
/// - Chrome (web): MediaPipe Pose di dalam iframe  -> pose_source_web.dart
/// - Android/iOS : kamera + Google ML Kit Pose      -> pose_source_mobile.dart
abstract class PoseSource {
  final ValueNotifier<PoseStatus> status = ValueNotifier(PoseStatus.loading);
  String? errorMessage;

  /// 'ai' = server AI terhubung, 'device' = deteksi di perangkat.
  final ValueNotifier<String> mode = ValueNotifier('device');
  String? modeNote;

  /// Pengenalan gerakan terbaru dari server AI (null di mode 'device').
  final ValueNotifier<AiResult?> ai = ValueNotifier(null);

  final StreamController<PoseFrame?> _frames = StreamController<PoseFrame?>.broadcast();

  /// Bingkai pose terbaru. null = tubuh tidak terdeteksi.
  Stream<PoseFrame?> get frames => _frames.stream;

  /// Menyalakan kamera. Hasilnya lewat [status].
  Future<void> start();

  /// Tampilan kamera (beserta kerangka tubuh).
  Widget buildPreview(BuildContext context);

  @protected
  void emit(PoseFrame? f) {
    if (!_frames.isClosed) _frames.add(f);
  }

  @protected
  void setMode(String m, {String? note}) {
    modeNote = note;
    mode.value = m;
    if (m != 'ai') ai.value = null;
  }

  @protected
  void emitAi(AiResult r) {
    ai.value = r;
  }

  @protected
  void setReady() {
    status.value = PoseStatus.ready;
  }

  @protected
  void fail(String message) {
    errorMessage = message;
    status.value = PoseStatus.error;
  }

  @mustCallSuper
  Future<void> dispose() async {
    await _frames.close();
    status.dispose();
    mode.dispose();
    ai.dispose();
  }
}
