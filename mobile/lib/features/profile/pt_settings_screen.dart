import 'package:flutter/material.dart';

import '../../core/config/api_config.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/async_builder.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/page_header.dart';
import '../authentication/logout.dart';
import '../authentication/session_controller.dart';
import '../personal_trainers/trainer.dart';
import '../personal_trainers/trainer_repository.dart';
import 'edit_profile_dialog.dart';
import 'pt_edit_sheets.dart';

/// Pengaturan Personal Trainer: profil keahlian, akun, dan info aplikasi.
class PtSettingsScreen extends StatelessWidget {
  const PtSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: AsyncBuilder<Trainer>(
          loader: TrainerRepository().me,
          builder: (context, trainer, reload) => _Body(trainer: trainer, reload: reload),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final Trainer trainer;
  final VoidCallback reload;
  const _Body({required this.trainer, required this.reload});

  void _saved(BuildContext context, bool ok, String message) {
    if (!ok) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    reload();
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Anda perlu login lagi untuk memakai aplikasi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) await performLogout(context);
  }

  @override
  Widget build(BuildContext context) {
    final user = session.user;
    final bio = trainer.bio.trim();
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        const PageHeader(title: 'Pengaturan', subtitle: 'Atur profil dan akun Anda'),
        const SizedBox(height: 16),
        _section('Profil Trainer', [
          _Tile(
            icon: Icons.workspace_premium_outlined,
            title: 'Spesialisasi',
            subtitle: trainer.specialization,
            onTap: () async {
              final ok = await showSpecializationSheet(context, trainer.specialization);
              if (context.mounted) _saved(context, ok, 'Spesialisasi diperbarui.');
            },
          ),
          _Tile(
            icon: Icons.military_tech_outlined,
            title: 'Pengalaman',
            subtitle: '${trainer.experienceYears} tahun',
            onTap: () async {
              final ok = await showExperienceSheet(context, trainer.experienceYears);
              if (context.mounted) _saved(context, ok, 'Pengalaman diperbarui.');
            },
          ),
          _Tile(
            icon: Icons.notes_outlined,
            title: 'Tentang Saya',
            subtitle: bio.isEmpty ? 'Belum diisi' : bio,
            onTap: () async {
              final ok = await showBioSheet(context, trainer.bio);
              if (context.mounted) _saved(context, ok, 'Profil diperbarui.');
            },
          ),
        ], 0),
        _section('Akun', [
          _Tile(
            icon: Icons.person_outline,
            title: 'Nama & No. WhatsApp',
            subtitle: '${user?.name ?? trainer.name}'
                '${(user?.phone ?? '').isEmpty ? '' : '  •  ${user!.phone}'}',
            onTap: () async {
              final ok = await showEditProfileDialog(context, isTrainer: true);
              if (context.mounted) _saved(context, ok, 'Data pribadi diperbarui.');
            },
          ),
          _Tile(
            icon: Icons.mail_outline,
            title: 'Email',
            subtitle: user?.email ?? '-',
          ),
          _Tile(
            icon: Icons.location_on_outlined,
            title: 'Cabang Gym',
            subtitle: trainer.gymName,
          ),
        ], 1),
        _section('Aplikasi', [
          _Tile(
            icon: Icons.dns_outlined,
            title: 'Alamat server',
            subtitle: ApiConfig.baseUrl,
          ),
          const _Tile(
            icon: Icons.info_outline,
            title: 'Versi aplikasi',
            subtitle: 'GymFit 1.0.0',
          ),
        ], 2),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
          child: FadeSlideIn(
            index: 3,
            child: SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Colors.redAccent),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => _confirmLogout(context),
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Keluar',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _section(String title, List<Widget> tiles, int index) {
    return FadeSlideIn(
      index: index,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black54)),
            ),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.line),
                boxShadow: softShadow(),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < tiles.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 66, color: AppColors.line),
                    tiles[i],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.lime,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: Colors.black),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.grey, fontSize: 12.5)),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right_rounded, color: Colors.black38),
          ],
        ),
      ),
    );
  }
}
