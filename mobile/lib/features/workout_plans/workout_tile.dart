import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'workout_plan.dart';

/// Kartu satu gerakan. Member: tombol centang [onToggleDone].
/// PT: tombol ubah/hapus lewat [onEdit] / [onDelete].
class WorkoutTile extends StatelessWidget {
  final WorkoutItem item;
  final VoidCallback? onToggleDone;

  /// Member: buka deteksi gerakan lewat kamera (centang otomatis).
  final VoidCallback? onDetect;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const WorkoutTile({
    super.key,
    required this.item,
    this.onToggleDone,
    this.onDetect,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final done = item.doneToday;
    final detail = StringBuffer('${item.sets} set × ${item.reps}');
    if (item.restSec != null && item.restSec! > 0) {
      detail.write(' • istirahat ${item.restSec} dtk');
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: done ? AppColors.lime : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: done ? AppColors.lime : AppColors.line),
        boxShadow: done
            ? [
                BoxShadow(
                  color: AppColors.lime.withValues(alpha: 0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ]
            : softShadow(0.04),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: done ? Colors.white : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.fitness_center, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.exercise,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 3),
                Text(detail.toString(), style: TextStyle(color: done ? Colors.black87 : Colors.grey.shade700, fontSize: 13)),
                if (item.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.note,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12, height: 1.3),
                  ),
                ],
              ],
            ),
          ),
          if (onDetect != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Deteksi gerakan (centang otomatis)',
              icon: const Icon(Icons.videocam_outlined, size: 24, color: Color(0xFF6B8E00)),
              onPressed: onDetect,
            ),
          if (onToggleDone != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: done ? 'Batalkan' : 'Tandai selesai',
              icon: Icon(
                done ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 28,
                color: done ? const Color(0xFF1B7F3A) : Colors.grey.shade400,
              ),
              onPressed: onToggleDone,
            ),
          if (onEdit != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit, size: 18, color: Colors.blue),
              tooltip: 'Ubah',
              onPressed: onEdit,
            ),
          if (onDelete != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
              tooltip: 'Hapus',
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
