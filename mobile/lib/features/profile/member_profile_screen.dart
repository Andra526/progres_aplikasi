import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/mascot.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/sakuga.dart';
import '../../shared/widgets/user_avatar.dart';
import '../authentication/logout.dart';
import '../authentication/session_controller.dart';
import '../memberships/membership.dart';
import '../dashboard/tab_signals.dart';
import '../memberships/membership_repository.dart';
import '../training_sessions/workout_history_sheet.dart';
import 'account_screens.dart';
import 'edit_profile_dialog.dart';
import 'profile_repository.dart';

class MemberProfileScreen extends StatefulWidget {
  const MemberProfileScreen({super.key});

  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen>
    with SingleTickerProviderStateMixin {
  final _repo = ProfileRepository();
  final _picker = ImagePicker();
  late final _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..forward();
  bool _busy = false;

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, String okMessage) async {
    setState(() => _busy = true);
    try {
      await action();
      _burst.forward(from: 0);
      _snack(okMessage);
    } catch (e) {
      _snack(errorMessage(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _openPhotoSheet() async {
    if (_busy) return;
    final hasPhoto = (session.user?.photoUrl ?? '').isNotEmpty;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _PhotoSheet(hasPhoto: hasPhoto),
    );
    if (action == null || !mounted) return;
    if (action == 'delete') {
      await _run(() => _repo.deletePhoto(), 'Foto profil dihapus.');
    } else {
      await _pick(action == 'camera' ? ImageSource.camera : ImageSource.gallery);
    }
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1080, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 3 * 1024 * 1024) {
        _snack('Ukuran foto maksimal 3 MB.');
        return;
      }
      final lower = file.name.toLowerCase();
      final type = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      await _run(
        () => _repo.uploadPhoto(bytes: bytes, filename: file.name, contentType: type),
        'Foto profil diperbarui!',
      );
    } catch (_) {
      _snack('Tidak bisa membuka kamera atau galeri.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            _hero(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  const MascotTip(
                    pose: MascotPose.flex,
                    title: 'Profil kamu',
                    message: 'Lengkapi datamu supaya PT dan GymFit AI bisa memberi saran yang lebih pas.',
                  ),
                  const SakugaSection('Pengaturan Akun'),
                  SakugaEntrance(
                    child: SakugaTile(
                      icon: Icons.history_rounded,
                      title: 'Riwayat Latihan',
                      subtitle: 'Lihat catatan sesi latihan sebelumnya',
                      onTap: () => showModalBottomSheet(
                        context: context,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (context) => const RiwayatLatihanBottomSheet(),
                      ),
                    ),
                  ),
                  SakugaEntrance(
                    index: 1,
                    child: SakugaTile(
                      icon: Icons.person_outline_rounded,
                      title: 'Data Pribadi',
                      subtitle: 'Ubah nama dan nomor HP',
                      onTap: () async {
                        final ok = await showEditProfileDialog(context);
                        if (ok) _snack('Data pribadi berhasil diperbarui!');
                      },
                    ),
                  ),
                  SakugaEntrance(
                    index: 2,
                    child: SakugaTile(
                      icon: Icons.settings_outlined,
                      title: 'Pengaturan Aplikasi',
                      subtitle: 'Ganti password dan info aplikasi',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => const AppSettingsScreen()),
                      ),
                    ),
                  ),
                  SakugaEntrance(
                    index: 3,
                    child: SakugaTile(
                      icon: Icons.help_outline_rounded,
                      title: 'Bantuan & Dukungan',
                      subtitle: 'Hubungi layanan pelanggan GymFit',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => const HelpScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SakugaEntrance(
                    index: 4,
                    child: Pressable(
                      onTap: () => performLogout(context),
                      child: Container(
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.redAccent, width: 1.6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.logout_rounded, size: 18, color: Colors.redAccent),
                            SizedBox(width: 8),
                            Text(
                              'Logout',
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ],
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

  Widget _hero() {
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
            Positioned(left: -50, bottom: -70, child: _circle(150, 0.10)),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 30),
                child: AnimatedBuilder(
                  animation: session,
                  builder: (context, _) {
                    final user = session.user;
                    return Column(
                      children: [
                        _avatar(user?.photoUrl, user?.name ?? ''),
                        const SizedBox(height: 16),
                        Text(
                          user?.name ?? '-',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          user?.email ?? '-',
                          style: const TextStyle(color: Colors.white60, fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        const _MembershipBadge(),
                      ],
                    );
                  },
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

  Widget _avatar(String? photoUrl, String name) {
    return Pressable(
      onTap: _openPhotoSheet,
      child: SizedBox(
        width: 112,
        height: 112,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: SpeedLinesPainter(_burst, AppColors.lime, radius: 110)),
            ),
            ScaleTransition(
              scale: CurvedAnimation(parent: _burst, curve: Curves.elasticOut),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    UserAvatar(photoUrl: photoUrl, name: name, size: 102, radius: 23),
                    if (_busy)
                      Container(
                        width: 102,
                        height: 102,
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(23),
                        ),
                        child: const Center(
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.black, width: 2),
                ),
                child: const Icon(Icons.camera_alt_rounded, size: 19),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pilihan foto profil: kamera, galeri, atau hapus.
class _PhotoSheet extends StatelessWidget {
  final bool hasPhoto;
  const _PhotoSheet({required this.hasPhoto});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SakugaSection('Foto Profil'),
            SakugaTile(
              icon: Icons.photo_camera_outlined,
              title: 'Ambil foto',
              subtitle: 'Gunakan kamera',
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            SakugaTile(
              icon: Icons.photo_library_outlined,
              title: hasPhoto ? 'Ganti dari galeri' : 'Pilih dari galeri',
              subtitle: 'JPG, PNG, atau WEBP, maksimal 3 MB',
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            if (hasPhoto)
              Pressable(
                onTap: () => Navigator.pop(context, 'delete'),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.redAccent, width: 1.4),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Hapus foto',
                        style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800),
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

/// Lencana status membership (memuat dari server).
class _MembershipBadge extends StatefulWidget {
  const _MembershipBadge();

  @override
  State<_MembershipBadge> createState() => _MembershipBadgeState();
}

class _MembershipBadgeState extends State<_MembershipBadge> {
  Membership? _data;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    memberTab.addListener(_onTab);
    _fetch();
  }

  @override
  void dispose() {
    memberTab.removeListener(_onTab);
    super.dispose();
  }

  /// Tab Profil dibuka kembali -> segarkan diam-diam (label lama tetap tampil).
  void _onTab() {
    if (memberTab.value == 3) _fetch();
  }

  Future<void> _fetch() async {
    try {
      final m = await MembershipRepository().active();
      if (!mounted) return;
      setState(() {
        _data = m;
        _done = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _done = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _done && _data != null;
    final label = !_done
        ? 'Memuat...'
        : active
            ? 'Member Aktif (${_data!.planName})'
            : 'Belum Member';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: active ? AppColors.lime : Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: active ? Colors.black : Colors.white,
        ),
      ),
    );
  }
}
