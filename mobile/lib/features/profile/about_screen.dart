import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/sakuga.dart';

class _Feature {
  final IconData icon;
  final String title;
  final String body;
  final List<String> chips;
  const _Feature(this.icon, this.title, this.body, [this.chips = const []]);
}

const _features = [
  _Feature(
    Icons.videocam_rounded,
    'Deteksi Gerakan',
    'Lewat kamera, fitur ini membantu member mengecek postur saat berlatih.',
  ),
  _Feature(
    Icons.restaurant_rounded,
    'Scan Makanan',
    'Member memotret makanannya, lalu aplikasi mengenali jenis makanan dan menampilkan perkiraan nutrisinya.',
    ['Kalori', 'Protein', 'Karbohidrat', 'Lemak'],
  ),
  _Feature(
    Icons.smart_toy_rounded,
    'Chatbot',
    'Member bisa bertanya seputar latihan, kebugaran, dan pola makan kapan saja, tanpa menunggu balasan trainer.',
  ),
];

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SakugaHeader(
              title: 'Tentang Aplikasi',
              subtitle: 'GymFit versi 1',
              icon: Icons.bolt_rounded,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SakugaEntrance(child: _VersionCard()),
                  const SakugaSection('Fitur berbasis AI'),
                  for (var i = 0; i < _features.length; i++)
                    SakugaEntrance(
                      index: i + 1,
                      child: _FeatureCard(feature: _features[i]),
                    ),
                  const SizedBox(height: 14),
                  const Center(
                    child: Text(
                      'GymFit · Versi 1',
                      style: TextStyle(color: Colors.grey, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu versi: "V1" menghantam masuk dengan ledakan garis kecepatan.
class _VersionCard extends StatefulWidget {
  const _VersionCard();

  @override
  State<_VersionCard> createState() => _VersionCardState();
}

class _VersionCardState extends State<_VersionCard>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: blackCardDecoration(radius: 12),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: SpeedLinesPainter(_c, AppColors.lime, radius: 160),
              ),
            ),
            Row(
              children: [
                ScaleTransition(
                  scale: CurvedAnimation(parent: _c, curve: Curves.elasticOut),
                  child: Container(
                    width: 76,
                    height: 76,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.lime,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'V1',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GymFit',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Booking personal trainer, pantau latihan & nutrisi dalam satu aplikasi.',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu fitur: saat ditekan, kotak ikon membalik warna (impact frame) dan garis kecepatan meledak.
class _FeatureCard extends StatefulWidget {
  final _Feature feature;
  const _FeatureCard({required this.feature});

  @override
  State<_FeatureCard> createState() => _FeatureCardState();
}

class _FeatureCardState extends State<_FeatureCard>
    with SingleTickerProviderStateMixin {
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );
  bool _down = false;

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.feature;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: () => _burst.forward(from: 0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(_down ? 6 : 0, 0, 0),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _down ? AppColors.limeSoft : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _down ? AppColors.limeDark : AppColors.line,
            width: 1.4,
          ),
          boxShadow: softShadow(0.05),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: SpeedLinesPainter(
                        _burst,
                        AppColors.limeDark,
                        radius: 70,
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 90),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _down ? AppColors.lime : Colors.black,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      f.icon,
                      color: _down ? Colors.black : AppColors.lime,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    f.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    f.body,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                  if (f.chips.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < f.chips.length; i++)
                          _chip(f.chips[i], i),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, int i) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + i * 110),
      curve: Curves.elasticOut,
      builder: (context, v, child) =>
          Transform.scale(scale: v.clamp(0.0, 2.0), child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.limeSoft,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.limeDark, width: 1.2),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
