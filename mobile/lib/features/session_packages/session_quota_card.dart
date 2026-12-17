import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

import 'session_package.dart';

/// Kartu "Sisa sesi: 5 dari 8" dengan bar progres.
/// [compact] = versi kecil untuk Beranda.
class SessionQuotaCard extends StatelessWidget {
  final SessionPackage pkg;
  final bool compact;
  final String? title;
  const SessionQuotaCard({super.key, required this.pkg, this.compact = false, this.title});

  @override
  Widget build(BuildContext context) {
    final exhausted = pkg.isExhausted;
    if (compact) return _dark(exhausted);
    final color = exhausted ? Colors.red : Colors.black;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(compact ? 12 : 16),
        border: Border.all(color: exhausted ? Colors.red.shade200 : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_available_outlined, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title ?? 'PT ${pkg.trainerName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
              Text(
                'Sisa sesi: ${pkg.remaining} dari ${pkg.total}',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pkg.progress,
              minHeight: 6,
              backgroundColor: Colors.grey.shade200,
              color: exhausted ? Colors.red : Colors.black,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            exhausted
                ? 'Kuota habis. Minta PT menambah kuota untuk booking lagi.'
                : '${pkg.used} selesai'
                      '${pkg.reserved > 0 ? ' • ${pkg.reserved} terjadwal/menunggu' : ''}',
            style: TextStyle(
              color: exhausted ? Colors.red : Colors.grey.shade600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  /// Gaya Beranda: kartu hitam, ikon dan progress lime.
  Widget _dark(bool exhausted) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: blackCardDecoration(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_available,
                  size: 18, color: exhausted ? Colors.redAccent : AppColors.lime),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title ?? 'PT ${pkg.trainerName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13, color: Colors.white),
                ),
              ),
              Text(
                'Sisa sesi: ${pkg.remaining} dari ${pkg.total}',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pkg.progress),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 7,
                backgroundColor: Colors.white24,
                color: exhausted ? Colors.redAccent : AppColors.lime,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            exhausted
                ? 'Kuota habis. Minta PT menambah kuota untuk booking lagi.'
                : '${pkg.used} selesai'
                      '${pkg.reserved > 0 ? ' • ${pkg.reserved} terjadwal/menunggu' : ''}',
            style: TextStyle(
              color: exhausted ? Colors.redAccent : Colors.white54,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
