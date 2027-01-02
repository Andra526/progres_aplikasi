import 'package:flutter/material.dart';

import 'mascot.dart';

/// Tampilan "belum ada isi": maskot + judul + keterangan.
/// [icon] dipertahankan agar pemanggil lama tetap valid; dipakai hanya bila ruang sangat sempit.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final MascotPose pose;

  /// Tinggi maskot; kosong = menyesuaikan ruang yang tersedia.
  final double? mascotHeight;

  const EmptyState({
    super.key,
    required this.title,
    this.icon = Icons.inbox_outlined,
    this.subtitle,
    this.pose = MascotPose.latihan,
    this.mascotHeight,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final bounded = c.hasBoundedHeight;
        final tight = bounded && c.maxHeight < 230;
        final h = tight ? 0.0 : (mascotHeight ?? (bounded && c.maxHeight < 420 ? 96.0 : 150.0));
        return Center(
          child: Padding(
            padding: EdgeInsets.all(tight ? 16 : 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (h > 0)
                  Mascot(pose: pose, height: h, bob: true)
                else
                  Icon(icon, size: 40, color: Colors.grey.shade400),
                SizedBox(height: h > 0 ? 14 : 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
