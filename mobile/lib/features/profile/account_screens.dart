import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/sakuga.dart';
import '../authentication/forgot_password_screen.dart';
import '../authentication/session_controller.dart';
import 'about_screen.dart';

/// Diisi saat build: --dart-define=SUPPORT_EMAIL=alamat@domain
const _supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = session.user;
    final name = (user?.name ?? '').trim();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SakugaHeader(
              title: 'Pengaturan',
              subtitle: 'Keamanan dan info aplikasi',
              icon: Icons.settings_rounded,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SakugaEntrance(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: blackCardDecoration(radius: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.lime,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              name.isEmpty ? '?' : name[0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name.isEmpty ? 'Pengguna' : name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user?.email ?? '',
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SakugaSection('Keamanan'),
                  SakugaEntrance(
                    index: 1,
                    child: SakugaTile(
                      icon: Icons.lock_reset_rounded,
                      title: 'Ganti Password',
                      subtitle: 'Verifikasi dengan kode OTP ke email',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              ForgotPasswordScreen(email: user?.email ?? ''),
                        ),
                      ),
                    ),
                  ),
                  const SakugaSection('Aplikasi'),
                  SakugaEntrance(
                    index: 2,
                    child: SakugaTile(
                      icon: Icons.info_outline_rounded,
                      title: 'Tentang Aplikasi',
                      subtitle: 'GymFit versi 1',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const AboutScreen(),
                        ),
                      ),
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

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faq = {
    'Bagaimana mengubah nama atau nomor HP?':
        'Buka Profil, lalu pilih Data Pribadi.',
    'Saya lupa password.': 'Tekan "Lupa password?" di halaman masuk, atau buka Pengaturan Aplikasi > Ganti Password.',
    'Kenapa riwayat latihan masih kosong?':
        'Riwayat muncul setelah PT menyelesaikan sesi Anda.',
    'Kode OTP tidak masuk.':
        'Cek folder spam, tunggu 60 detik, lalu kirim ulang.',
  };

  @override
  Widget build(BuildContext context) {
    final entries = _faq.entries.toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SakugaHeader(
              title: 'Bantuan',
              subtitle: 'Pertanyaan yang sering diajukan',
              icon: Icons.support_agent_rounded,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SakugaSection('FAQ'),
                  for (var i = 0; i < entries.length; i++)
                    SakugaEntrance(
                      index: i,
                      child: _FaqItem(
                        question: entries[i].key,
                        answer: entries[i].value,
                      ),
                    ),
                  if (_supportEmail.isNotEmpty) ...[
                    const SakugaSection('Masih butuh bantuan?'),
                    SakugaEntrance(
                      index: entries.length,
                      child: _contactCard(context),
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

  Widget _contactCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: blackCardDecoration(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Hubungi layanan pelanggan',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            _supportEmail,
            style: TextStyle(color: Colors.white60, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          ShineButton(
            label: 'Kirim Email',
            icon: Icons.email_outlined,
            height: 50,
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              if (!await launchUrl(
                Uri(scheme: 'mailto', path: _supportEmail),
              )) {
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

/// Kartu FAQ: bar lime menyentak masuk saat dibuka, panah berputar.
class _FaqItem extends StatefulWidget {
  final String question;
  final String answer;
  const _FaqItem({required this.question, required this.answer});

  @override
  State<_FaqItem> createState() => _FaqItemState();
}

class _FaqItemState extends State<_FaqItem> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => setState(() => _open = !_open),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: _open ? AppColors.limeSoft : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _open ? AppColors.limeDark : AppColors.line,
            width: 1.4,
          ),
          boxShadow: softShadow(0.05),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutBack,
                width: _open ? 6 : 0,
                decoration: const BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.horizontal(
                    left: Radius.circular(8),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                widget.question,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                            AnimatedRotation(
                              turns: _open ? 0.5 : 0,
                              duration: const Duration(milliseconds: 220),
                              child: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                              ),
                            ),
                          ],
                        ),
                        if (_open) ...[
                          const SizedBox(height: 8),
                          Text(
                            widget.answer,
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 13.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
