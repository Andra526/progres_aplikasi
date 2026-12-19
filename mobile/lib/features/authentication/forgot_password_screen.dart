import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/errors/error_message.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/helpers/json_utils.dart';
import '../../shared/widgets/fx.dart';

/// Email -> OTP -> password baru -> berhasil.
class ForgotPasswordScreen extends StatefulWidget {
  final String email;
  const ForgotPasswordScreen({super.key, this.email = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  late final _email = TextEditingController(text: widget.email);
  final _otp = TextEditingController();
  final _otpFocus = FocusNode();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );

  int _step = 0;
  bool _busy = false;
  bool _hide = true;
  int _errorTick = 0;
  int _cooldown = 0;
  Timer? _timer;
  String _token = '';
  String? _message;
  String? _info;

  @override
  void dispose() {
    _timer?.cancel();
    _shake.dispose();
    _otpFocus.dispose();
    for (final c in [_email, _otp, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fail(String m) {
    _message = m;
    _errorTick++;
    _shake.forward(from: 0);
  }

  void _startCooldown() {
    _timer?.cancel();
    _cooldown = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
      _info = null;
    });
    try {
      await action();
    } catch (e) {
      _fail(errorMessage(e));
      if (_step == 1) _otp.clear();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _send() async {
    await ApiClient.instance.post(
      '/auth/forgot-password',
      body: {'email': _email.text.trim()},
    );
    _otp.clear();
    _step = 1;
    _startCooldown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _otpFocus.requestFocus();
    });
  }

  Future<void> _next() async {
    if (_step == 0) {
      if (!_email.text.contains('@'))
        return _fail('Masukkan email yang valid.');
      await _send();
    } else if (_step == 1) {
      if (_otp.text.length != 6) return _fail('Kode OTP terdiri dari 6 digit.');
      final data = await ApiClient.instance.post(
        '/auth/verify-otp',
        body: {'email': _email.text.trim(), 'otp': _otp.text.trim()},
      );
      _token = asString(asMap(data)['resetToken']);
      _step = 2;
    } else if (_password.text.length < 6) {
      _fail('Password minimal 6 karakter.');
    } else if (_password.text != _confirm.text) {
      _fail('Konfirmasi password tidak sama.');
    } else {
      await ApiClient.instance.post(
        '/auth/reset-password',
        body: {'resetToken': _token, 'password': _password.text},
      );
      _step = 3;
    }
  }

  void _autoSubmit() {
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted && _step == 1 && !_busy && _otp.text.length == 6) _run(_next);
    });
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Lupa Password',
      'Verifikasi OTP',
      'Password Baru',
      'Berhasil',
    ];
    final hints = [
      'Masukkan email akunmu, kami kirim kode OTP 6 digit.',
      'Jika email terdaftar, kode dikirim ke ${_email.text.trim()}. Berlaku 5 menit.',
      'Buat password baru dan ketik ulang untuk konfirmasi.',
      'Semuanya beres. Masuk lagi dengan password barumu.',
    ];
    const buttons = [
      'Kirim Kode OTP',
      'Verifikasi',
      'Simpan Password',
      'Kembali ke Login',
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            _header(titles[_step], hints[_step]),
            Transform.translate(
              offset: const Offset(0, -34),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: AnimatedBuilder(
                  animation: _shake,
                  builder: (context, child) {
                    final t = _shake.value;
                    final dx = math.sin(t * math.pi * 7) * (1 - t) * 14;
                    return Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    );
                  },
                  child: _card(buttons[_step]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(String title, String hint) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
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
            Positioned(right: -50, top: -40, child: _circle(190, 0.18)),
            Positioned(left: -40, bottom: -60, child: _circle(150, 0.10)),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 24, 62),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              for (var i = 0; i < 4; i++)
                                Expanded(
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 350),
                                    curve: Curves.easeOutCubic,
                                    height: 5,
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: BoxDecoration(
                                      color: i <= _step
                                          ? AppColors.lime
                                          : Colors.white.withValues(
                                              alpha: 0.18,
                                            ),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            hint,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 13.5,
                              height: 1.4,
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

  Widget _circle(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.lime.withValues(alpha: alpha),
    ),
  );

  Widget _card(String buttonLabel) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: softShadow(0.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween(begin: const Offset(0.12, 0), end: Offset.zero)
                    .animate(
                      CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
                    ),
                child: child,
              ),
            ),
            child: KeyedSubtree(key: ValueKey(_step), child: _stepBody()),
          ),
          if (_message != null) _notice(_message!, error: true),
          if (_info != null) _notice(_info!, error: false),
          const SizedBox(height: 20),
          _ShineButton(
            label: buttonLabel,
            icon: _step == 3
                ? Icons.login_rounded
                : Icons.arrow_forward_rounded,
            loading: _busy,
            onTap: _busy
                ? null
                : _step == 3
                ? () => Navigator.pop(context)
                : () => _run(_next),
          ),
        ],
      ),
    );
  }

  Widget _notice(String text, {required bool error}) {
    final color = error ? Colors.redAccent : const Color(0xFF4F6B00);
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: error ? const Color(0xFFFDE8E8) : AppColors.limeSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(
            error
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _stepBody() {
    switch (_step) {
      case 0:
        return _field(
          _email,
          'Email',
          Icons.alternate_email_rounded,
          type: TextInputType.emailAddress,
        );
      case 1:
        return Column(
          children: [
            const Text(
              'Masukkan kode OTP',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 16),
            _OtpBoxes(
              controller: _otp,
              focus: _otpFocus,
              errorTick: _errorTick,
              onComplete: _autoSubmit,
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _busy || _cooldown > 0
                  ? null
                  : () => _run(() async {
                      await _send();
                      _info =
                          'Kode baru dikirim. Cek email, termasuk folder spam.';
                    }),
              child: Text(
                _cooldown > 0
                    ? 'Kirim ulang kode (${_cooldown}s)'
                    : 'Kirim ulang kode',
                style: TextStyle(
                  color: _cooldown > 0 ? Colors.grey : Colors.black,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      case 2:
        return Column(
          children: [
            _field(
              _password,
              'Password baru',
              Icons.lock_outline_rounded,
              obscure: _hide,
              suffix: IconButton(
                icon: Icon(
                  _hide
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: Colors.grey,
                  size: 20,
                ),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
            const SizedBox(height: 12),
            _field(
              _confirm,
              'Konfirmasi password',
              Icons.lock_reset_rounded,
              obscure: _hide,
            ),
          ],
        );
      default:
        return const _SuccessBurst();
    }
  }

  Widget _field(
    TextEditingController c,
    String label,
    IconData icon, {
    bool obscure = false,
    TextInputType? type,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: color, width: width),
    );
    return TextField(
      controller: c,
      obscureText: obscure,
      keyboardType: type,
      cursorColor: Colors.black,
      style: const TextStyle(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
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
      ),
    );
  }
}

/// 6 kotak OTP dengan efek ala sakuga: impact frame (warna terbalik sesaat),
/// cincin kejut, kotak aktif berdenyut, garis kecepatan saat lengkap, kilat merah saat salah.
class _OtpBoxes extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final int errorTick;
  final VoidCallback onComplete;

  const _OtpBoxes({
    required this.controller,
    required this.focus,
    required this.errorTick,
    required this.onComplete,
  });

  @override
  State<_OtpBoxes> createState() => _OtpBoxesState();
}

class _OtpBoxesState extends State<_OtpBoxes> with TickerProviderStateMixin {
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);
  int _len = 0;
  int _last = -1;

  @override
  void initState() {
    super.initState();
    _len = widget.controller.text.length;
    widget.controller.addListener(_onText);
    widget.focus.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onText() {
    final n = widget.controller.text.length;
    if (n > _len) {
      _last = n - 1;
      _pop.forward(from: 0);
      if (n == 6) {
        _sweep.forward(from: 0);
        widget.onComplete();
      }
    }
    _len = n;
    _rebuild();
  }

  @override
  void didUpdateWidget(covariant _OtpBoxes old) {
    super.didUpdateWidget(old);
    if (old.errorTick != widget.errorTick) _flash.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    widget.focus.removeListener(_rebuild);
    _pop.dispose();
    _flash.dispose();
    _sweep.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    return SizedBox(
      height: 64,
      child: Stack(
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([_pop, _flash, _pulse]),
            builder: (context, _) => Row(
              children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _box(i, text)),
                ],
              ],
            ),
          ),
          IgnorePointer(
            child: CustomPaint(
              size: Size.infinite,
              painter: _SweepPainter(_sweep),
            ),
          ),
          // Input asli: transparan, hanya menangkap ketukan dan ketikan.
          Positioned.fill(
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focus,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              showCursor: false,
              enableInteractiveSelection: false,
              style: const TextStyle(color: Colors.transparent),
              cursorColor: Colors.transparent,
              decoration: const InputDecoration(
                border: InputBorder.none,
                fillColor: Colors.transparent,
                counterText: '',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _box(int i, String text) {
    final ch = i < text.length ? text[i] : '';
    final active = widget.focus.hasFocus && text.length < 6 && i == text.length;
    final popping = i == _last && _pop.isAnimating;
    final pv = popping ? _pop.value : 1.0;
    final impact = popping && pv < 0.16;
    final scale = popping ? 1 + 0.24 * math.sin(pv * math.pi) : 1.0;
    final err = _flash.isAnimating ? 1 - _flash.value : 0.0;
    final pulse = _pulse.value;

    var bg = ch.isEmpty ? const Color(0xFFF7F7F4) : Colors.white;
    var border = ch.isEmpty ? const Color(0xFFDDDDD6) : Colors.black;
    var fg = Colors.black;
    if (active) border = AppColors.limeDark;
    if (impact) {
      bg = Colors.black;
      fg = AppColors.lime;
      border = AppColors.lime;
    }
    if (err > 0) {
      bg = Color.lerp(bg, const Color(0xFFFFE3E3), err)!;
      border = Color.lerp(border, Colors.redAccent, err)!;
    }

    return Transform.scale(
      scale: scale,
      child: CustomPaint(
        foregroundPainter: popping ? _RingPainter(pv) : null,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: border,
              width: active || ch.isNotEmpty ? 2 : 1.4,
            ),
            boxShadow: [
              if (active)
                BoxShadow(
                  color: AppColors.lime.withValues(alpha: 0.35 + 0.35 * pulse),
                  blurRadius: 10 + 8 * pulse,
                  spreadRadius: 1,
                ),
              if (impact)
                BoxShadow(
                  color: AppColors.lime.withValues(alpha: 0.9),
                  blurRadius: 18,
                  spreadRadius: 2,
                ),
            ],
          ),
          child: ch.isNotEmpty
              ? Text(
                  ch,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                )
              : active
              ? Container(
                  width: 2,
                  height: 24,
                  color: Colors.black.withValues(alpha: 1 - pulse),
                )
              : null,
        ),
      ),
    );
  }
}

/// Cincin kejut yang melebar dari kotak yang baru diisi.
class _RingPainter extends CustomPainter {
  final double t;
  _RingPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).inflate(2 + 16 * t);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(6 + 8 * t)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5 + 2.5 * (1 - t)
        ..color = AppColors.limeDark.withValues(alpha: (1 - t).clamp(0.0, 1.0)),
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t;
}

/// Garis kecepatan horizontal yang menyapu kotak OTP saat kode lengkap.
class _SweepPainter extends CustomPainter {
  final Animation<double> t;
  _SweepPainter(this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v <= 0 || v >= 1) return;
    final e = Curves.easeOut.transform(v);
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2
      ..color = AppColors.limeDark.withValues(alpha: (1 - v) * 0.9);
    for (var k = 0; k < 6; k++) {
      final y = size.height * (0.08 + k * 0.17);
      final len = size.width * (0.3 + 0.1 * (k % 3));
      final x = -len + (size.width + len * 2) * e - k * 6;
      canvas.drawLine(Offset(x, y), Offset(x + len, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _SweepPainter old) => false;
}

/// Garis kecepatan memancar dari tengah (efek benturan).
class _SpeedLinesPainter extends CustomPainter {
  final Animation<double> t;
  final Color color;
  final double? radius;
  _SpeedLinesPainter(this.t, this.color, {this.radius}) : super(repaint: t);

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
  bool shouldRepaint(covariant _SpeedLinesPainter old) => false;
}

/// Kilau diagonal yang melintas di tombol.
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
class _ShineButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final VoidCallback? onTap;

  const _ShineButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.onTap,
  });

  @override
  State<_ShineButton> createState() => _ShineButtonState();
}

class _ShineButtonState extends State<_ShineButton>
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
          height: 56,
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
                  painter: _SpeedLinesPainter(_burst, Colors.black),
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

/// Layar berhasil: lingkaran centang membal dengan ledakan garis kecepatan.
class _SuccessBurst extends StatefulWidget {
  const _SuccessBurst();

  @override
  State<_SuccessBurst> createState() => _SuccessBurstState();
}

class _SuccessBurstState extends State<_SuccessBurst>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();
  late final _scale = CurvedAnimation(parent: _c, curve: Curves.elasticOut);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _SpeedLinesPainter(_c, AppColors.limeDark, radius: 90),
            ),
          ),
          ScaleTransition(
            scale: _scale,
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: Colors.black,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.lime.withValues(alpha: 0.6),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                color: AppColors.lime,
                size: 52,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
