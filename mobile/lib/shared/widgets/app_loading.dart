import 'package:flutter/material.dart';

import 'mascot.dart';

/// Indikator memuat bermaskot (lihat [MascotLoader]).
class AppLoading extends StatelessWidget {
  const AppLoading({super.key});

  @override
  Widget build(BuildContext context) => const MascotLoader();
}
