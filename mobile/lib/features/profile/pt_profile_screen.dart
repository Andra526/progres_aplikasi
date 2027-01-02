import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/action_button.dart';
import '../../shared/widgets/async_builder.dart';
import '../../shared/widgets/mascot.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/page_header.dart';
import '../authentication/logout.dart';
import '../authentication/session_controller.dart';
import '../personal_trainers/trainer.dart';
import '../personal_trainers/trainer_repository.dart';
import 'edit_profile_dialog.dart';
import 'pt_edit_sheets.dart';
import 'pt_settings_screen.dart';

class PtProfileScreen extends StatelessWidget {
  const PtProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: AsyncBuilder<Trainer>(
          loader: TrainerRepository().me,
          builder: (context, trainer, reload) => AnimatedBuilder(
            animation: session,
            builder: (context, child) => _content(context, trainer, reload),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Trainer trainer, VoidCallback reload) {
    final user = session.user;
    final name = user?.name ?? trainer.name;

    Future<void> openSettings() async {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PtSettingsScreen()),
      );
      reload();
    }

    void toast(String m) =>
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

    return RefreshIndicator(
      onRefresh: () async => reload(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          PageHeader(
            title: 'Profil',
            subtitle: 'Kelola akun dan keahlian Anda',
            mascot: MascotPose.flex,
            trailing: squareIconButton(
              icon: Icons.settings_outlined,
              tooltip: 'Pengaturan',
              onTap: openSettings,
            ),
          ),
          const SizedBox(height: 18),
          FadeSlideIn(child: _heroCard(context, trainer, name, user?.email ?? '', reload)),
          const SizedBox(height: 14),
          FadeSlideIn(
            index: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: [
                  _statBox(Icons.military_tech_outlined, '${trainer.experienceYears} Thn', 'Pengalaman'),
                  const SizedBox(width: 10),
                  _statBox(Icons.chat_bubble_outline, '${trainer.reviewsCount}', 'Ulasan'),
                  const SizedBox(width: 10),
                  _statBox(Icons.star_rounded, '${trainer.rating}', 'Rating'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            index: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.line),
                  boxShadow: softShadow(),
                ),
                child: Column(
                  children: [
                    _infoTile(
                      Icons.person_outline,
                      'Nama',
                      name,
                      onEdit: () async {
                        final ok = await showEditProfileDialog(context, isTrainer: true);
                        if (ok) toast('Nama berhasil diperbarui!');
                      },
                    ),
                    const Divider(height: 1, indent: 66, color: AppColors.line),
                    _infoTile(
                      Icons.workspace_premium_outlined,
                      'Spesialisasi',
                      trainer.specialization,
                      onEdit: () async {
                        final ok = await showSpecializationSheet(
                          context,
                          trainer.specialization,
                        );
                        if (ok) {
                          toast('Spesialisasi diperbarui.');
                          reload();
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 66, color: AppColors.line),
                    _infoTile(Icons.location_on_outlined, 'Cabang Gym', trainer.gymName),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            index: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: InkWell(
                onTap: openSettings,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.line),
                    boxShadow: softShadow(),
                  ),
                  child: Row(
                    children: [
                      _limeBox(Icons.settings_outlined),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('Pengaturan',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: Colors.black38),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 22),
            child: MascotTip(
              pose: MascotPose.latihan,
              title: 'Profil yang lengkap',
              message: 'Perbarui spesialisasi dan fotomu agar member lebih mudah memilihmu.',
            ),
          ),
          const SizedBox(height: 22),
          FadeSlideIn(
            index: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: ActionButton(
                onTap: () => performLogout(context),
                label: 'Logout',
                icon: Icons.logout_rounded,
                tone: ActionTone.danger,
                height: 52,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Kartu hitam: avatar lime, nama, email, spesialisasi (bisa diubah).
  Widget _heroCard(
    BuildContext context,
    Trainer trainer,
    String name,
    String email,
    VoidCallback reload,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: blackCardDecoration(radius: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.lime.withValues(alpha: 0.45),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.fitness_center, size: 30, color: Colors.black),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white54, fontSize: 12.5),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Personal Trainer',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.workspace_premium, color: AppColors.lime, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Spesialisasi',
                            style: TextStyle(color: Colors.white54, fontSize: 11)),
                        Text(
                          trainer.specialization,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.lime,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      minimumSize: const Size(0, 34),
                    ),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await showSpecializationSheet(
                        context,
                        trainer.specialization,
                      );
                      if (ok) {
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Spesialisasi diperbarui.')),
                        );
                        reload();
                      }
                    },
                    child: const Text('Ganti',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _limeBox(IconData icon) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: AppColors.lime,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, size: 20, color: Colors.black),
  );

  Widget _infoTile(IconData icon, String title, String value, {VoidCallback? onEdit}) {
    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _limeBox(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            if (onEdit != null) const Icon(Icons.edit_outlined, size: 18, color: Colors.black45),
          ],
        ),
      ),
    );
  }

  Widget _statBox(IconData icon, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
          boxShadow: softShadow(),
        ),
        child: Column(
          children: [
            Icon(icon, size: 22, color: AppColors.limeDark),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
