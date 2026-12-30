import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_config.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/mascot.dart';
import '../authentication/auth_repository.dart';
import '../gym_selection/gym_repository.dart';

/// Layar pembuka bergaya neon lime. Urutan animasi:
/// logo muncul bercahaya -> kilatan cincin orbit -> "GymFit" meluncur masuk ->
/// tagline -> bar progres "Menyiapkan aplikasi...".
///
/// Sambil animasi berjalan, sesi login dicek. Setelah selesai, pengguna
/// diarahkan ke beranda (jika sudah login) atau ke halaman login.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const Color _bg = Color(0xFF030303);
  static const String _logoAsset = 'assets/images/logo.png';

  /// Waktu minimal splash tampil agar seluruh animasi terlihat utuh.
  static const Duration _minDuration = Duration(milliseconds: 2400);

  /// Animasi intro (logo, orbit, judul, tagline).
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  /// Isi bar progres.
  late final AnimationController _progress = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _intro.dispose();
    _progress.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    _intro.forward();
    // Bar baru mulai bergerak setelah judul & tagline tampil.
    Future<void>.delayed(const Duration(milliseconds: 1000), () {
      if (!mounted) return;
      _progress.animateTo(
        0.9,
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeInOut,
      );
    });
    final minWait = Future<void>.delayed(_minDuration);

    // Jika token tersimpan masih valid, langsung ke beranda sesuai role.
    // Jika tidak / server tidak terjangkau, arahkan ke login.
    String route = AppRouter.login;
    try {
      final user = await AuthRepository().restore();
      if (user != null) {
        route = AppRouter.homeFor(user.role);
        // Panaskan cache sambil splash berjalan: Beranda & tab Cabang langsung terisi.
        unawaited(GymRepository().list().then((_) {}, onError: (_) {}));
      }
    } catch (_) {}

    await minWait;
    if (!mounted) return;
    await _progress.animateTo(
      1,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    // Pindah dengan fade halus (bukan transisi geser bawaan).
    final settings = RouteSettings(name: route);
    final target =
        AppRouter.onGenerateRoute(settings) as MaterialPageRoute<void>;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder<void>(
        settings: settings,
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (ctx, _, _) => target.builder(ctx),
        transitionsBuilder: (ctx, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
          child: child,
        ),
      ),
    );
  }

  /// Nilai 0..1 untuk segmen [a, b] dari animasi intro.
  double _seg(double a, double b, [Curve curve = Curves.easeOutCubic]) {
    final t = ((_intro.value - a) / (b - a)).clamp(0.0, 1.0);
    return curve.transform(t);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final barWidth = math.min(width * 0.64, 330.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _CornerPainter()),
            Positioned(left: 0, right: 0, bottom: 0, child: _mascotPeek(MediaQuery.sizeOf(context))),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: AnimatedBuilder(
                    animation: _intro,
                    builder: (context, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _logo(),
                        const SizedBox(height: 6),
                        _title(),
                        const SizedBox(height: 10),
                        _tagline(),
                        const SizedBox(height: 56),
                        _bottom(barWidth),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Logo + cahaya + kilatan cincin orbit.
  Widget _logo() {
    const size = 150.0;
    final appear = _seg(0.04, 0.30, Curves.easeOutBack);
    final fade = _seg(0.04, 0.22);
    // Cahaya berdenyut halus setelah logo muncul.
    final pulse = 0.78 + 0.22 * math.sin(_intro.value * math.pi * 4);
    final glow = fade * pulse;
    final orbit = _seg(0.28, 0.62, Curves.easeInOut);

    return SizedBox(
      width: 280,
      height: 230,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: (0.85 * glow).clamp(0.0, 1.0),
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: Image.asset(_logoAsset, width: size * 1.05),
            ),
          ),
          Opacity(
            opacity: fade,
            child: Transform.scale(
              scale: 0.7 + 0.3 * appear,
              child: Image.asset(_logoAsset, width: size),
            ),
          ),
          if (orbit > 0 && orbit < 1)
            CustomPaint(
              size: const Size(280, 230),
              painter: _OrbitPainter(orbit),
            ),
        ],
      ),
    );
  }

  Widget _title() {
    final v = _seg(0.46, 0.72);
    return Opacity(
      opacity: v,
      child: Transform.translate(
        offset: Offset(-70 * (1 - v), 0),
        child: const Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'Gym', style: TextStyle(color: Colors.white)),
              TextSpan(text: 'Fit', style: TextStyle(color: AppColors.lime)),
            ],
          ),
          style: TextStyle(
            fontSize: 54,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            letterSpacing: -1.5,
            height: 1.1,
            shadows: [Shadow(color: Color(0x33FFFFFF), blurRadius: 16)],
          ),
        ),
      ),
    );
  }

  Widget _tagline() {
    final v = _seg(0.66, 0.84);
    return Opacity(
      opacity: v,
      child: Transform.translate(
        offset: Offset(0, 8 * (1 - v)),
        child: const Text(
          AppConfig.tagline,
          style: TextStyle(
            fontSize: 16,
            color: Color(0xFFE6E6E6),
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  /// Bar progres berbingkai + teks "Menyiapkan aplikasi...".
  /// Maskot mengintip dari bawah. Hanya tampil bila layar cukup tinggi agar tidak menabrak bar loading.
  Widget _mascotPeek(Size size) {
    final room = size.height - 560;
    if (room < 90) return const SizedBox.shrink();
    final h = math.min(room * 0.85, 150.0);
    return AnimatedBuilder(
      animation: _intro,
      builder: (context, _) {
        final v = _seg(0.7, 0.96, Curves.easeOutBack);
        return IgnorePointer(
          child: Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, (1 - v) * 46),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: h * 1.15,
                        height: h * 1.15,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.lime.withValues(alpha: 0.10),
                        ),
                      ),
                      Mascot(pose: MascotPose.flex, height: h, popIn: false),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _bottom(double barWidth) {
    final v = _seg(0.76, 0.92);
    return Opacity(
      opacity: v,
      child: Column(
        children: [
          SizedBox(
            width: barWidth,
            height: 14,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF0B0B0B),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF3A3A3A), width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(1.5),
                child: AnimatedBuilder(
                  animation: _progress,
                  builder: (context, _) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: _progress.value.clamp(0.0, 1.0),
                      heightFactor: 1, // tanpa ini tinggi isi = 0 (tak terlihat)
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.lime, Color(0xFFB8F02A)],
                          ),
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.lime.withValues(alpha: 0.7),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Menyiapkan aplikasi...',
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF9A9A9A),
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kilatan cincin elips yang mengitari logo (muncul sebentar lalu hilang).
class _OrbitPainter extends CustomPainter {
  final double p; // 0..1
  const _OrbitPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.38);

    final rect = Rect.fromCenter(center: Offset.zero, width: 250, height: 96);
    final head = -math.pi * 0.2 + p * math.pi * 2.3;
    final sweep = math.pi * (0.5 + 0.9 * math.sin(p * math.pi));
    final alpha = math.sin(p * math.pi).clamp(0.0, 1.0);

    Paint stroke(double w, Color color, {double blur = 0}) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = color
      ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;

    canvas.drawArc(
      rect,
      head - sweep,
      sweep,
      false,
      stroke(9, AppColors.lime.withValues(alpha: 0.55 * alpha), blur: 8),
    );
    canvas.drawArc(
      rect,
      head - sweep,
      sweep,
      false,
      stroke(2.6, const Color(0xFFE9FF9A).withValues(alpha: alpha)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.p != p;
}

/// Pita & garis cahaya diagonal di pojok kiri-atas dan kanan-bawah.
class _CornerPainter extends CustomPainter {
  const _CornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width;
    _corner(canvas, u, 1.0);
    canvas.save();
    canvas.translate(size.width, size.height);
    canvas.rotate(math.pi);
    _corner(canvas, u, 1.5); // sudut kanan-bawah: garis cahaya lebih panjang
    canvas.restore();
  }

  void _corner(Canvas canvas, double u, double len) {
    const lime = AppColors.lime;

    // Segitiga cahaya di sudut.
    final wedge = Path()
      ..moveTo(0, 0)
      ..lineTo(0.27 * u, 0)
      ..lineTo(0, 0.25 * u)
      ..close();
    canvas.drawPath(
      wedge,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            lime.withValues(alpha: 0.30),
            lime.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, 0.27 * u, 0.25 * u)),
    );

    // Pita gelap kehijauan di bawah segitiga.
    final band = Path()
      ..moveTo(0.33 * u, 0)
      ..lineTo(0.38 * u, 0)
      ..lineTo(0, 0.38 * u)
      ..lineTo(0, 0.33 * u)
      ..close();
    canvas.drawPath(band, Paint()..color = lime.withValues(alpha: 0.05));

    // Garis cahaya tipis (gradasi memudar di ujung).
    void streak(Offset a, Offset b, double w, double alpha) {
      final shader = LinearGradient(
        colors: [
          lime.withValues(alpha: 0),
          lime.withValues(alpha: alpha),
          lime.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromPoints(a, b));
      canvas.drawLine(
        a,
        b,
        Paint()
          ..shader = shader
          ..strokeWidth = w + 5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..shader = shader
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );
    }

    streak(Offset(0.36 * u, 0), Offset((0.36 - 0.26 * len) * u, 0.26 * len * u),
        1.6, 0.85);
    streak(Offset(0.22 * u, 0), Offset((0.22 - 0.2 * len) * u, 0.2 * len * u),
        1.0, 0.45);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
