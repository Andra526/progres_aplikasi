import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../authentication/forgot_password_screen.dart';
import '../authentication/session_controller.dart';

/// Diisi saat build: --dart-define=SUPPORT_EMAIL=alamat@domain
const _supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Aplikasi')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.lock_reset),
            title: const Text('Ganti Password'),
            subtitle: const Text('Verifikasi dengan kode OTP ke email'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ForgotPasswordScreen(email: session.user?.email ?? ''),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Tentang Aplikasi'),
            onTap: () => showAboutDialog(context: context, applicationName: 'GymFit'),
          ),
        ],
      ),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faq = {
    'Bagaimana mengubah nama atau nomor HP?': 'Buka Profil, lalu pilih Data Pribadi.',
    'Saya lupa password.': 'Tekan "Lupa password?" di halaman masuk, atau buka Pengaturan Aplikasi > Ganti Password.',
    'Kenapa riwayat latihan masih kosong?': 'Riwayat muncul setelah PT menyelesaikan sesi Anda.',
    'Kode OTP tidak masuk.': 'Cek folder spam, tunggu 60 detik, lalu kirim ulang.',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bantuan & Dukungan')),
      body: ListView(
        children: [
          for (final e in _faq.entries)
            ExpansionTile(
              title: Text(e.key),
              children: [Padding(padding: const EdgeInsets.all(16), child: Text(e.value))],
            ),
          if (_supportEmail.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.email_outlined),
              title: const Text('Hubungi kami'),
              subtitle: const Text(_supportEmail),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                if (!await launchUrl(Uri(scheme: 'mailto', path: _supportEmail))) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Tidak ada aplikasi email.')),
                  );
                }
              },
            ),
        ],
      ),
    );
  }
}
