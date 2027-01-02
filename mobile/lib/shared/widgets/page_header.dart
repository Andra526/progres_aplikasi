import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'mascot.dart';

/// Judul halaman besar (tanpa AppBar) + subjudul. Tombol kembali muncul
/// otomatis bila halaman dibuka lewat Navigator.push.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Bila diisi, maskot ikut tampil di sisi kanan judul.
  final MascotPose? mascot;
  const PageHeader({super.key, required this.title, this.subtitle, this.trailing, this.mascot});

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (canPop) ...[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: squareIconButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.maybePop(context),
                size: 44,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!,
                      style: const TextStyle(color: Colors.grey, fontSize: 14)),
                ],
              ],
            ),
          ),
          if (mascot != null)
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 4),
              child: Mascot(pose: mascot!, height: 68, bob: true),
            ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Tombol persegi membulat putih (ikon) seperti di desain.
Widget squareIconButton({
  required IconData icon,
  required VoidCallback onTap,
  double size = 48,
  String? tooltip,
}) {
  return Tooltip(
    message: tooltip ?? '',
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
          boxShadow: softShadow(),
        ),
        child: Icon(icon, color: Colors.black87),
      ),
    ),
  );
}
