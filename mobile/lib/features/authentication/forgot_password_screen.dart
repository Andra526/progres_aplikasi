import 'package:flutter/material.dart';

import '../../core/errors/error_message.dart';
import '../../core/network/api_client.dart';
import '../../shared/helpers/json_utils.dart';
import '../../shared/widgets/app_text_field.dart';

/// Email -> OTP -> password baru -> berhasil.
class ForgotPasswordScreen extends StatefulWidget {
  final String email;
  const ForgotPasswordScreen({super.key, this.email = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.email);
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  int _step = 0;
  bool _busy = false;
  String _token = '';
  String? _message;

  @override
  void dispose() {
    for (final c in [_email, _otp, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } catch (e) {
      _message = errorMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _send() async {
    await ApiClient.instance.post('/auth/forgot-password', body: {'email': _email.text.trim()});
    _otp.clear();
    _step = 1;
  }

  Future<void> _next() async {
    if (_step == 0) {
      await _send();
    } else if (_step == 1) {
      final data = await ApiClient.instance.post('/auth/verify-otp',
          body: {'email': _email.text.trim(), 'otp': _otp.text.trim()});
      _token = asString(asMap(data)['resetToken']);
      _step = 2;
    } else if (_password.text.length < 6) {
      _message = 'Password minimal 6 karakter.';
    } else if (_password.text != _confirm.text) {
      _message = 'Konfirmasi password tidak sama.';
    } else {
      await ApiClient.instance.post('/auth/reset-password',
          body: {'resetToken': _token, 'password': _password.text});
      _step = 3;
    }
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['Lupa Password', 'Verifikasi OTP', 'Buat Password Baru', 'Berhasil'];
    final hints = [
      'Masukkan email akunmu untuk menerima kode OTP.',
      'Jika email terdaftar, kode 6 digit dikirim ke ${_email.text.trim()}. Berlaku 5 menit.',
      'Masukkan password baru dan konfirmasinya.',
      'Password berhasil diperbarui. Silakan masuk dengan password baru.',
    ];
    const buttons = ['Kirim Kode OTP', 'Verifikasi', 'Simpan Password', 'Selesai'];
    return Scaffold(
      appBar: AppBar(title: Text(titles[_step])),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_step == 3) const Icon(Icons.check_circle, color: Colors.green, size: 72),
          Text(hints[_step]),
          const SizedBox(height: 16),
          if (_step == 0)
            AppTextField(controller: _email, label: 'Email', keyboardType: TextInputType.emailAddress),
          if (_step == 1)
            AppTextField(controller: _otp, label: 'Kode OTP', keyboardType: TextInputType.number),
          if (_step == 2) ...[
            AppTextField(controller: _password, label: 'Password baru', obscure: true),
            const SizedBox(height: 12),
            AppTextField(controller: _confirm, label: 'Konfirmasi password', obscure: true),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!, style: const TextStyle(color: Colors.redAccent)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy
                ? null
                : _step == 3
                    ? () => Navigator.pop(context)
                    : () => _run(_next),
            child: Text(_busy ? 'Memproses...' : buttons[_step]),
          ),
          if (_step == 1)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                        await _send();
                        _message = 'Permintaan terkirim. Kode baru bisa diminta tiap 60 detik.';
                      }),
              child: const Text('Kirim ulang kode'),
            ),
        ],
      ),
    );
  }
}
