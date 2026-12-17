import 'package:flutter/foundation.dart';

/// Alamat layanan AI deteksi gerakan (folder ai-service di proyek ini).
///
/// Ubah lewat:
///   flutter run --dart-define=AI_WS_URL=ws://192.168.1.10:8000/ws/workout
///   (wajib untuk HP asli: isi dengan IP komputer yang menjalankan run-ai.bat)
/// Matikan AI (selalu deteksi di perangkat):
///   flutter run --dart-define=AI_WS_URL=off
///
/// Bila layanan AI tidak menyala / tidak terjangkau, aplikasi otomatis memakai
/// deteksi di perangkat (MediaPipe di Chrome, ML Kit di Android).
class AiConfig {
  static const String _override = String.fromEnvironment('AI_WS_URL');

  /// null = AI dimatikan.
  static String? get wsUrl {
    if (_override == 'off') return null;
    if (_override.isNotEmpty) return _override;
    // Emulator Android mengakses komputer host lewat 10.0.2.2
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'ws://10.0.2.2:8000/ws/workout';
    }
    return 'ws://localhost:8000/ws/workout';
  }
}
