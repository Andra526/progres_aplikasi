import 'package:flutter/material.dart';

class AppColors {
  static const Color background = Color(0xFFF9F9F9);
  static const Color primary = Color(0xFF111111);
  static const Color darkCard = Color(0xFF1E1E1E);
  static const Color accent = Colors.redAccent;

  /// Hijau lime khas desain: ikon tile, progress, tombol utama, lencana.
  static const Color lime = Color(0xFFC8F03C);
  static const Color limeSoft = Color(0xFFEAF9B8);
  static const Color limeDark = Color(0xFF8FB300);

  /// Ungu untuk ikon lokasi dan lingkaran ikon aktivitas.
  static const Color purple = Color(0xFF7C3AED);
  static const Color purpleSoft = Color(0xFFEDE7FF);

  static const Color line = Color(0xFFEDEDED);
}

/// Bayangan lembut untuk kartu putih.
List<BoxShadow> softShadow([double opacity = 0.05]) => [
  BoxShadow(
    color: Colors.black.withValues(alpha: opacity),
    blurRadius: 14,
    offset: const Offset(0, 5),
  ),
];

/// Kartu hitam bergradasi tipis (kartu status, ringkasan).
BoxDecoration blackCardDecoration({double radius = 20}) => BoxDecoration(
  gradient: const LinearGradient(
    colors: [Color(0xFF0E0E0E), Color(0xFF262626)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
  borderRadius: BorderRadius.circular(radius),
  boxShadow: [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.18),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
  ],
);
