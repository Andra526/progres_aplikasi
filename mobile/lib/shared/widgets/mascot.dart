import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Pose maskot GymFit (rubah lime). Gambar ada di assets/images/.
enum MascotPose {
  /// Minum dari botol: login, menunggu, istirahat.
  minum('assets/images/maskot_minum.png'),

  /// Pamer otot: semangat, tips, pencapaian.
  flex('assets/images/maskot_flex.png'),

  /// Angkat dumbbell: latihan, halaman kosong, chatbot.
  latihan('assets/images/maskot_latihan.png');

  final String asset;
  const MascotPose(this.asset);
}

const String kMascotFaceAsset = 'assets/images/maskot_wajah.png';

/// Maskot dengan animasi opsional: muncul membal ([popIn]) dan mengambang pelan ([bob]).
class Mascot extends StatefulWidget {
  final MascotPose pose;
  final double height;
  final bool bob;
  final bool popIn;
  final bool flip;

  const Mascot({
    super.key,
    this.pose = MascotPose.latihan,
    this.height = 120,
    this.bob = false,
    this.popIn = true,
    this.flip = false,
  });

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.bob) _bob.repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    Widget img = Image.asset(
      widget.pose.asset,
      height: widget.height,
      fit: BoxFit.contain,
      cacheHeight: (widget.height * dpr).round().clamp(1, 720).toInt(),
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true, // hiasan
    );
    if (widget.flip) img = Transform.flip(flipX: true, child: img);
    if (widget.bob) {
      final bob = CurvedAnimation(parent: _bob, curve: Curves.easeInOut);
      img = AnimatedBuilder(
        animation: bob,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, -widget.height * 0.04 * bob.value), child: child),
        child: img,
      );
    }
    if (!widget.popIn) return img;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.6 + 0.4 * v, alignment: Alignment.bottomCenter, child: child),
      ),
      child: img,
    );
  }
}

/// Avatar bulat berisi wajah maskot (header chatbot, balon jawaban).
class MascotAvatar extends StatelessWidget {
  final double size;

  /// Bila diisi, ada cincin lime yang membesar dan memudar di belakang avatar.
  final Animation<double>? pulse;

  const MascotAvatar({super.key, this.size = 40, this.pulse});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final core = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(color: AppColors.purpleSoft, shape: BoxShape.circle),
      child: ClipOval(
        child: Image.asset(
          kMascotFaceAsset,
          fit: BoxFit.cover,
          cacheWidth: (size * dpr).round().clamp(1, 256).toInt(),
          excludeFromSemantics: true,
        ),
      ),
    );
    final p = pulse;
    if (p == null) return core;
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: p,
        builder: (context, child) {
          final ring = size * (1 + 0.4 * p.value);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: ring,
                height: ring,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.lime.withValues(alpha: 0.35 * (1 - p.value)),
                ),
              ),
              child!,
            ],
          );
        },
        child: core,
      ),
    );
  }
}

/// Tips harian singkat (umum dan aman) yang berganti tiap hari.
class MascotTips {
  MascotTips._();

  static const List<String> _tips = [
    'Jangan lupa minum air putih ya! Tubuh yang terhidrasi berlatih lebih nyaman.',
    'Pemanasan 5–10 menit dulu sebelum angkat beban supaya otot siap dan aman.',
    'Konsisten itu kunci. Latihan singkat tapi rutin lebih baik daripada sekali tapi lama.',
    'Cukup tidur 7–8 jam. Otot pulih dan berkembang saat kamu istirahat!',
    'Sertakan protein di setiap waktu makan untuk membantu pemulihan otot.',
    'Fokus ke teknik dulu, beban belakangan. Gerakan yang benar hasilnya maksimal.',
    'Istirahat 1–2 menit antar set supaya tenaga terkumpul lagi.',
    'Peregangan setelah latihan membantu otot tidak kaku.',
    'Satu langkah kecil hari ini lebih baik daripada menunggu sempurna.',
    'Rayakan progres kecilmu. Kamu sudah lebih kuat dari kemarin!',
  ];

  static String today() {
    final d = DateTime.now();
    final dayOfYear = d.difference(DateTime(d.year, 1, 1)).inDays;
    return _tips[dayOfYear % _tips.length];
  }
}

/// Maskot yang "bicara" lewat balon: dipakai di sela-sela konten agar aplikasi terasa hidup.
class MascotTip extends StatelessWidget {
  final MascotPose pose;
  final String? title;
  final String message;
  final bool mascotOnRight;

  const MascotTip({
    super.key,
    required this.message,
    this.title,
    this.pose = MascotPose.flex,
    this.mascotOnRight = false,
  });

  @override
  Widget build(BuildContext context) {
    final mascot = Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Mascot(pose: pose, height: 84, bob: true),
    );
    final bubble = Expanded(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
              boxShadow: softBubbleShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  message,
                  style: TextStyle(fontSize: 12.5, height: 1.4, color: Colors.grey.shade800),
                ),
              ],
            ),
          ),
          // Ekor balon menunjuk ke maskot.
          Positioned(
            left: mascotOnRight ? null : -5,
            right: mascotOnRight ? -5 : null,
            bottom: 30,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    left: mascotOnRight ? BorderSide.none : const BorderSide(color: AppColors.line),
                    bottom: const BorderSide(color: AppColors.line),
                    right: mascotOnRight ? const BorderSide(color: AppColors.line) : BorderSide.none,
                    top: mascotOnRight ? const BorderSide(color: AppColors.line) : BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: mascotOnRight ? [bubble, const SizedBox(width: 10), mascot] : [mascot, const SizedBox(width: 12), bubble],
    );
  }

  static final List<BoxShadow> softBubbleShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];
}

/// Pemuat bermaskot: dipakai di mana pun data sedang dimuat. Di ruang sempit
/// (sheet/dialog kecil) otomatis menjadi indikator putar biasa.
class MascotLoader extends StatelessWidget {
  final String label;
  const MascotLoader({super.key, this.label = 'Sebentar ya, lagi disiapkan…'});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final tight = c.hasBoundedHeight && c.maxHeight < 190;
        if (tight) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: Colors.black),
            ),
          );
        }
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Mascot(pose: MascotPose.latihan, height: 104, bob: true, popIn: false),
                const SizedBox(height: 12),
                Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 10),
                SizedBox(
                  width: 84,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: const LinearProgressIndicator(
                      minHeight: 4,
                      color: AppColors.lime,
                      backgroundColor: AppColors.limeSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
