import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/error_message.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/mascot.dart';
import 'auth_repository.dart';
import 'forgot_password_screen.dart';
import 'google_sign_in_button.dart';

/// Warna khusus halaman masuk (diambil dari desain maskot).
const Color _navy = Color(0xFF23253F);
const Color _brandLime = Color(0xFFB5E52A);
const Color _linkPurple = Color(0xFF6422E6);
const Color _fieldBorder = Color(0xFFE4E4E0);

/// Kunci penyimpanan untuk "Ingat saya" (hanya email/No. HP, tidak pernah password).
const String _rememberKey = 'remember_identifier';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _repo = AuthRepository();

  bool _hidePassword = true;
  bool _remember = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Isi otomatis email/No. HP yang diingat dari login sebelumnya.
  Future<void> _loadRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_rememberKey);
      if (!mounted || saved == null || saved.isEmpty) return;
      setState(() {
        _identifier.text = saved;
        _remember = true;
      });
    } catch (_) {}
  }

  Future<void> _saveRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_remember) {
        await prefs.setString(_rememberKey, _identifier.text.trim());
      } else {
        await prefs.remove(_rememberKey);
      }
    } catch (_) {}
  }

  Future<void> _submit() async {
    if (_identifier.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Isi email/No. HP dan password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await _repo.login(
        identifier: _identifier.text,
        password: _password.text,
      );
      if (!mounted) return;
      if (user.role == Roles.superadmin) {
        await _repo.logout();
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'Superadmin memakai panel web (bukan aplikasi HP).';
        });
        return;
      }
      await _saveRemembered();
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRouter.homeFor(user.role));
    } catch (e) {
      if (!mounted) return;
      // Kosongkan password agar bisa langsung diketik ulang.
      _password.clear();
      setState(() {
        _loading = false;
        _error = errorMessage(e);
      });
    }
  }

  void _openForgotPassword() {
    final id = _identifier.text.trim();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ForgotPasswordScreen(email: id.contains('@') ? id : ''),
      ),
    );
  }

  // ---------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final mascotHeight = (height * 0.2).clamp(118.0, 190.0);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          const _Blobs(),
          SafeArea(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FadeSlideIn(child: _brand()),
                    const SizedBox(height: 8),
                    FadeSlideIn(index: 1, child: _mascotHero(mascotHeight)),
                    const SizedBox(height: 6),
                    FadeSlideIn(index: 2, child: _heading()),
                    const SizedBox(height: 18),
                    FadeSlideIn(index: 3, child: _fields()),
                    const SizedBox(height: 6),
                    FadeSlideIn(index: 4, child: _rememberRow()),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      _errorBox(),
                    ],
                    const SizedBox(height: 16),
                    FadeSlideIn(index: 5, child: _loginButton()),
                    const SizedBox(height: 18),
                    FadeSlideIn(index: 6, child: _orDivider()),
                    const SizedBox(height: 18),
                    FadeSlideIn(
                      index: 7,
                      child: GoogleSignInButton(
                        onError: (m) => setState(() => _error = m),
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(index: 8, child: _registerRow()),
                    const SizedBox(height: 4),
                    FadeSlideIn(index: 9, child: _statusLink()),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Logo dumbbell + "GymFit" + tagline.
  Widget _brand() {
    return Column(
      children: [
        const SizedBox(
          width: 46,
          height: 30,
          child: CustomPaint(painter: _DumbbellPainter()),
        ),
        const SizedBox(height: 4),
        RichText(
          text: const TextSpan(
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.2,
              color: _navy,
            ),
            children: [
              TextSpan(text: 'Gym'),
              TextSpan(
                text: 'Fit',
                style: TextStyle(color: _brandLime),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Train Smarter, Live Healthier',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  /// Maskot minum + garis semangat kecil di dekat kepalanya.
  Widget _mascotHero(double h) {
    return Center(
      child: SizedBox(
        width: h * 1.3,
        height: h + 6,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Mascot(pose: MascotPose.minum, height: h, bob: true),
            const Align(
              alignment: Alignment(-0.34, -0.9),
              child: SizedBox(
                width: 30,
                height: 24,
                child: CustomPaint(painter: _SparkPainter()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Masuk',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: Colors.black,
          ),
        ),
        SizedBox(height: 2),
        Text(
          'Gunakan email atau No. HP akunmu.',
          style: TextStyle(color: Color(0xFF6B6B66), fontSize: 14),
        ),
      ],
    );
  }

  Widget _fields() {
    return Column(
      children: [
        _field(
          controller: _identifier,
          hint: 'Email atau No. HP',
          icon: Icons.mail_outline_rounded,
          type: TextInputType.emailAddress,
          action: TextInputAction.next,
          autofill: const [AutofillHints.username, AutofillHints.email],
        ),
        const SizedBox(height: 12),
        _field(
          controller: _password,
          hint: 'Password',
          icon: Icons.lock_outline_rounded,
          obscure: _hidePassword,
          action: TextInputAction.done,
          autofill: const [AutofillHints.password],
          onSubmit: _loading ? null : _submit,
          suffix: IconButton(
            tooltip: _hidePassword
                ? 'Tampilkan password'
                : 'Sembunyikan password',
            icon: Icon(
              _hidePassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: Colors.grey.shade600,
              size: 21,
            ),
            onPressed: () => setState(() => _hidePassword = !_hidePassword),
          ),
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? type,
    TextInputAction? action,
    bool obscure = false,
    Widget? suffix,
    Iterable<String>? autofill,
    VoidCallback? onSubmit,
  }) {
    return TextField(
      controller: controller,
      keyboardType: type,
      textInputAction: action,
      obscureText: obscure,
      // Di web, autofill browser diduga membuat teks tidak bisa dihapus.
      autofillHints: kIsWeb ? null : autofill,
      onSubmitted: onSubmit == null ? null : (_) => onSubmit(),
      style: const TextStyle(fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey.shade600, fontSize: 15),
        prefixIcon: Icon(icon, color: Colors.black87, size: 22),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 17, horizontal: 8),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _fieldBorder, width: 1.4),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.black87, width: 1.6),
        ),
      ),
    );
  }

  Widget _rememberRow() {
    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _remember = !_remember),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: _remember ? Colors.black : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _remember ? Colors.black : Colors.black45,
                      width: 1.6,
                    ),
                  ),
                  child: _remember
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: AppColors.lime,
                        )
                      : null,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Ingat saya',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: _openForgotPassword,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            child: Text(
              'Lupa Password?',
              style: TextStyle(
                color: _linkPurple,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _errorBox() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDE8E8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.redAccent,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loginButton() {
    return Pressable(
      onTap: _loading ? null : _submit,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _loading ? AppColors.limeSoft : AppColors.lime,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: AppColors.lime.withValues(alpha: 0.5),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: _loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.black,
                ),
              )
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Masuk',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
      ),
    );
  }

  Widget _orDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: Color(0xFFE7E5E0))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'atau',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFFE7E5E0))),
      ],
    );
  }

  Widget _registerRow() {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => Navigator.pushNamed(context, AppRouter.register),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Belum punya akun? ',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13.5),
            ),
            const Text(
              'Daftar sekarang',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: _linkPurple,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tautan kecil menuju status pendaftaran PT (fitur lama tetap ada).
  Widget _statusLink() {
    return Center(
      child: TextButton.icon(
        onPressed: () => Navigator.pushNamed(context, AppRouter.ptStatus),
        icon: const Icon(Icons.assignment_turned_in_outlined, size: 17),
        label: const Text('Cek Status Pendaftaran PT'),
        style: TextButton.styleFrom(
          foregroundColor: Colors.grey.shade700,
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Gumpalan lime lembut di latar (kiri atas dan kanan).
class _Blobs extends StatelessWidget {
  const _Blobs();

  Widget _blob(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.lime.withValues(alpha: alpha),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(left: -90, top: -70, child: _blob(250, 0.20)),
          Positioned(right: -110, top: h * 0.2, child: _blob(260, 0.17)),
          Positioned(left: -80, bottom: h * 0.08, child: _blob(190, 0.13)),
        ],
      ),
    );
  }
}

/// Ikon dumbbell lime berkontur navy (logo di atas tulisan GymFit).
class _DumbbellPainter extends CustomPainter {
  const _DumbbellPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = AppColors.lime;
    final stroke = Paint()
      ..color = _navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;

    void rr(double x, double y, double rw, double rh, double r) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, rw, rh),
        Radius.circular(r),
      );
      canvas.drawRRect(rect, fill);
      canvas.drawRRect(rect, stroke);
    }

    rr(w * 0.2, h * 0.4, w * 0.6, h * 0.2, 2); // batang
    rr(w * 0.0, h * 0.2, w * 0.13, h * 0.6, 3); // pelat luar kiri
    rr(w * 0.12, h * 0.02, w * 0.17, h * 0.96, 4); // pelat dalam kiri
    rr(w * 0.71, h * 0.02, w * 0.17, h * 0.96, 4); // pelat dalam kanan
    rr(w * 0.87, h * 0.2, w * 0.13, h * 0.6, 3); // pelat luar kanan
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Tiga garis semangat kecil di dekat kepala maskot.
class _SparkPainter extends CustomPainter {
  const _SparkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.05, size.height * 0.55),
      Offset(size.width * 0.2, size.height * 0.1),
      p,
    );
    canvas.drawLine(
      Offset(size.width * 0.42, size.height * 0.6),
      Offset(size.width * 0.5, size.height * 0.05),
      p,
    );
    canvas.drawLine(
      Offset(size.width * 0.78, size.height * 0.5),
      Offset(size.width * 0.62, size.height * 0.08),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
