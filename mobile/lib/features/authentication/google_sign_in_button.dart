import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/router/app_router.dart';
import '../../shared/widgets/fx.dart';
import 'auth_repository.dart';

/// Client ID tipe "Web" dari Google Cloud Console.
/// Jalankan dengan: flutter run --dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com
const String _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

/// Tombol "Masuk dengan Google". Berhasil -> langsung ke beranda sesuai peran.
class GoogleSignInButton extends StatefulWidget {
  final String label;
  final ValueChanged<String> onError;
  const GoogleSignInButton({
    super.key,
    this.label = 'Masuk dengan Google',
    required this.onError,
  });

  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  bool _busy = false;

  Future<void> _signIn() async {
    if (_googleClientId.isEmpty) {
      widget.onError(
        'Login Google belum dikonfigurasi. Jalankan dengan --dart-define=GOOGLE_CLIENT_ID=...',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final google = GoogleSignIn(
        scopes: const ['email', 'profile'],
        clientId: kIsWeb ? _googleClientId : null,
        serverClientId: kIsWeb ? null : _googleClientId,
      );
      await google.signOut(); // selalu tampilkan pilihan akun
      final account = await google.signIn();
      if (account == null) {
        if (mounted) setState(() => _busy = false);
        return; // dibatalkan pengguna
      }
      final auth = await account.authentication;
      if (auth.idToken == null && auth.accessToken == null) {
        throw 'Gagal mengambil token dari Google.';
      }
      final repo = AuthRepository();
      final user = await repo.loginWithGoogle(
        idToken: auth.idToken,
        accessToken: auth.idToken == null ? auth.accessToken : null,
      );
      if (!mounted) return;
      if (user.role == Roles.superadmin) {
        await repo.logout();
        if (!mounted) return;
        setState(() => _busy = false);
        widget.onError('Superadmin memakai panel web (bukan aplikasi HP).');
        return;
      }
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRouter.homeFor(user.role),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      debugPrint('Google sign-in gagal: $e');
      widget.onError(e is String ? e : _describe(e));
    }
  }

  /// Pesan ramah, tetapi tetap menyebut penyebab asli dari Google supaya mudah dilacak.
  String _describe(Object e) {
    if (e is ApiException) return e.message;
    final raw = e.toString();
    final lower = raw.toLowerCase();
    if (lower.contains('people.googleapis.com') ||
        lower.contains('people api') ||
        lower.contains('has not been used')) {
      return 'People API belum diaktifkan di Google Cloud. Aktifkan "People API" lalu coba lagi.';
    }
    if (lower.contains('popup_blocked')) {
      return 'Popup Google diblokir browser. Izinkan popup untuk localhost lalu coba lagi.';
    }
    if (lower.contains('origin_mismatch') || lower.contains('redirect_uri')) {
      return 'Alamat http://localhost:5000 belum terdaftar di Authorized JavaScript origins.';
    }
    final short = raw.length > 140 ? '${raw.substring(0, 140)}…' : raw;
    return 'Login Google gagal: $short';
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: _busy ? null : _signIn,
      child: Container(
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDADCE0), width: 1.4),
        ),
        child: _busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _googleMark(),
                  const SizedBox(width: 12),
                  Text(
                    widget.label,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ],
              ),
      ),
    );
  }

  /// Huruf "G" berwarna (tanpa file gambar).
  Widget _googleMark() {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => const LinearGradient(
        colors: [Color(0xFF4285F4), Color(0xFF34A853), Color(0xFFFBBC05), Color(0xFFEA4335)],
        stops: [0.0, 0.4, 0.7, 1.0],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ).createShader(r),
      child: const Text(
        'G',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1),
      ),
    );
  }
}
