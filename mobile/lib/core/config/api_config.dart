import 'package:flutter/foundation.dart';

/// Alamat backend online (Vercel).
/// Bisa diganti sementara lewat:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000
class ApiConfig {
  static const String _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    return 'https://progres-aplikasi.vercel.app';
  }

  static const Duration timeout = Duration(seconds: 30);
}