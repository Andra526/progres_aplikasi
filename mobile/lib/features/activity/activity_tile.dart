import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'activity.dart';

/// Satu baris log aktivitas (ikon + judul + keterangan + waktu).
/// Item pembayaran menampilkan lencana status (Menunggu / Berhasil / Gagal);
/// bila [onTap] diisi, baris bisa diketuk (mis. lanjutkan pembayaran).
class ActivityTile extends StatelessWidget {
  final ActivityItem item;
  final VoidCallback? onTap;
  const ActivityTile({super.key, required this.item, this.onTap});

  @override
  Widget build(BuildContext context) {
    final pay = item.payment;
    final tinted = pay != null;
    // Layar sempit: waktu ditaruh di bawah teks supaya judul punya ruang lebih.
    final narrow = MediaQuery.of(context).size.width < 360;
    final timeText = Text(
      formatActivityTime(item.at),
      style: const TextStyle(color: Colors.grey, fontSize: 11),
    );
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tinted ? item.color.withValues(alpha: 0.12) : AppColors.purpleSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              item.icon,
              size: 17,
              color: tinted ? item.color : AppColors.purple,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                if (item.subtitle.isNotEmpty)
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                  ),
                if (narrow) ...[const SizedBox(height: 2), timeText],
                if (pay != null) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _statusBadge(pay),
                      if (onTap != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Ketuk untuk bayar',
                              style: TextStyle(
                                color: item.color,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Icon(Icons.chevron_right, size: 14, color: item.color),
                          ],
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (!narrow) ...[const SizedBox(width: 8), timeText],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: content,
    );
  }

  Widget _statusBadge(PaymentInfo pay) {
    final label = pay.isPending
        ? 'Menunggu pembayaran'
        : pay.isFailed
        ? 'Gagal'
        : 'Berhasil';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: item.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: item.color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
