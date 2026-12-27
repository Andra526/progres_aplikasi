import 'package:flutter/foundation.dart';

/// Sinyal antar tab pada kerangka Member. Tab dipertahankan agar tidak dimuat ulang
/// tiap berpindah, jadi tab yang datanya bisa berubah (Beranda, Profil) memakai
/// sinyal ini untuk menyegarkan diri saat dibuka kembali.

/// Dinaikkan saat pengguna kembali ke tab Beranda.
final ValueNotifier<int> homeRefresh = ValueNotifier<int>(0);

/// Indeks tab Member yang sedang aktif (0 Beranda, 1 Latihan, 2 Cabang, 3 Profil).
final ValueNotifier<int> memberTab = ValueNotifier<int>(0);
