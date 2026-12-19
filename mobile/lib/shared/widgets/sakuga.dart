import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'fx.dart';

/// Garis kecepatan memancar dari tengah (efek benturan ala sakuga).
class SpeedLinesPainter extends CustomPainter {
  final Animation<double> t;
  final Color color;
  final double? radius;
  SpeedLinesPainter(this.t, this.color, {this.radius}) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v <= 0 || v >= 1) return;
    final c = size.center(Offset.zero);
    final r = radius ?? size.width * 0.5;
    final e = Curves.easeOut.transform(v);
    const count = 28;
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.6 + 2 * (1 - v)
      ..color = color.withValues(alpha: (1 - v).clamp(0.0, 1.0));
    for (var i = 0; i < count; i++) {
      final a = i * 2 * math.pi / count + (i.isEven ? 0.04 : -0.03);
      final inner = r * 0.25 + r * 0.9 * e;
      final len = r * 0.45 * (1 - v) * (0.6 + 0.4 * ((i * 7) % 5) / 4);
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * inner, c + d * (inner + len), p);
    }
  }

  @override
  bool shouldRepaint(covariant SpeedLinesPainter old) => false;
}

class _ShinePainter extends CustomPainter {
  final Animation<double> t;
  _ShinePainter(this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value > 0.5) return;
    final p = Curves.easeInOut.transform(t.value / 0.5);
    final x = -60 + (size.width + 120) * p;
    final path = Path()
      ..moveTo(x, 0)
      ..lineTo(x + 34, 0)
      ..lineTo(x + 4, size.height)
      ..lineTo(x - 30, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: 0.5));
  }

  @override
  bool shouldRepaint(covariant _ShinePainter old) => false;
}

/// Tombol lime kotak: kilau berkala, glow berdenyut, ledakan garis saat ditekan.
class ShineButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final double height;
  final VoidCallback? onTap;

  const ShineButton({
    super.key,
    required this.label,
    required this.icon,
    this.loading = false,
    this.height = 56,
    required this.onTap,
  });

  @override
  State<ShineButton> createState() => _ShineButtonState();
}

class _ShineButtonState extends State<ShineButton>
    with TickerProviderStateMixin {
  late final _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void dispose() {
    _shine.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Pressable(
      onTap: enabled
          ? () {
              _burst.forward(from: 0);
              widget.onTap!();
            }
          : null,
      child: AnimatedBuilder(
        animation: _shine,
        builder: (context, child) => Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: enabled ? AppColors.lime : AppColors.limeSoft,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: AppColors.lime.withValues(
                  alpha: enabled
                      ? 0.3 + 0.2 * math.sin(_shine.value * 2 * math.pi)
                      : 0,
                ),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _ShinePainter(_shine)),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: SpeedLinesPainter(_burst, Colors.black),
                ),
              ),
              widget.loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.black,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(widget.icon, size: 18),
                      ],
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dekorasi input bersudut kotak dengan border lime saat fokus.
InputDecoration squareDecoration(
  String label,
  IconData icon, {
  Widget? suffix,
  String? helper,
}) {
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(6),
    borderSide: BorderSide(color: color, width: width),
  );
  return InputDecoration(
    labelText: label,
    helperText: helper,
    helperMaxLines: 2,
    labelStyle: const TextStyle(color: Colors.grey, fontSize: 14),
    floatingLabelStyle: const TextStyle(
      color: Colors.black,
      fontWeight: FontWeight.w700,
    ),
    prefixIcon: Icon(icon, color: Colors.black54, size: 20),
    suffixIcon: suffix,
    filled: true,
    fillColor: const Color(0xFFF7F7F4),
    enabledBorder: border(const Color(0xFFDDDDD6), 1.4),
    focusedBorder: border(AppColors.limeDark, 2),
  );
}

/// Masuk dengan "smear": meluncur dari kiri sambil miring lalu menegak.
class SakugaEntrance extends StatelessWidget {
  final Widget child;
  final int index;
  const SakugaEntrance({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + index * 90),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.translationValues((1 - v) * -28, 0, 0)
            ..multiply(Matrix4.skewX((1 - v) * -0.22)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Header gelap halaman: ikon dengan ledakan garis kecepatan saat halaman dibuka.
class SakugaHeader extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  const SakugaHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  State<SakugaHeader> createState() => _SakugaHeaderState();
}

class _SakugaHeaderState extends State<SakugaHeader>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _circle(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.lime.withValues(alpha: alpha),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0E0E0E), Color(0xFF2A2A2A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(right: -50, top: -40, child: _circle(180, 0.18)),
            Positioned(left: -40, bottom: -60, child: _circle(140, 0.10)),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 24, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: SpeedLinesPainter(
                                      _c,
                                      AppColors.lime,
                                      radius: 80,
                                    ),
                                  ),
                                ),
                                ScaleTransition(
                                  scale: CurvedAnimation(
                                    parent: _c,
                                    curve: Curves.elasticOut,
                                  ),
                                  child: Container(
                                    width: 56,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: AppColors.lime,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      widget.icon,
                                      color: Colors.black,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.subtitle,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Judul bagian dengan penanda kotak lime.
class SakugaSection extends StatelessWidget {
  final String label;
  const SakugaSection(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Row(
        children: [
          Container(width: 8, height: 8, color: AppColors.lime),
          const SizedBox(width: 8),
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Baris menu: saat ditekan, kotak ikon "impact frame" (warna terbalik) dan baris menyentak ke kanan.
class SakugaTile extends StatefulWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  const SakugaTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  State<SakugaTile> createState() => _SakugaTileState();
}

class _SakugaTileState extends State<SakugaTile> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(_down ? 6 : 0, 0, 0),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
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
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _down ? AppColors.lime : Colors.black,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                widget.icon,
                color: _down ? Colors.black : AppColors.lime,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  if (widget.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle!,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            AnimatedSlide(
              duration: const Duration(milliseconds: 110),
              offset: Offset(_down ? 0.4 : 0, 0),
              child: const Icon(
                Icons.chevron_right_rounded,
                color: Colors.black45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
