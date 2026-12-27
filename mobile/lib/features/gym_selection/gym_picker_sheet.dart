import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/network_thumb.dart';
import 'gym.dart';

/// Lembar pilih cabang (bottom sheet): daftar kartu yang mudah disentuh,
/// pencarian bila cabang banyak, dan penanda cabang terpilih / membership aktif.
/// Mengembalikan [Gym] yang dipilih lewat Navigator.pop.
Future<Gym?> showGymPicker(
  BuildContext context, {
  required List<Gym> gyms,
  required String? selectedId,
  String? activeGymId,
}) {
  return showModalBottomSheet<Gym>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    showDragHandle: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _GymPickerSheet(
      gyms: gyms,
      selectedId: selectedId,
      activeGymId: activeGymId,
    ),
  );
}

class _GymPickerSheet extends StatefulWidget {
  final List<Gym> gyms;
  final String? selectedId;
  final String? activeGymId;
  const _GymPickerSheet({
    required this.gyms,
    required this.selectedId,
    required this.activeGymId,
  });

  @override
  State<_GymPickerSheet> createState() => _GymPickerSheetState();
}

class _GymPickerSheetState extends State<_GymPickerSheet> {
  String _query = '';

  bool get _searchable => widget.gyms.length > 5;

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final matched = widget.gyms.where(
      (g) =>
          q.isEmpty ||
          g.name.toLowerCase().contains(q) ||
          g.city.toLowerCase().contains(q) ||
          g.address.toLowerCase().contains(q),
    );
    // Urutan: cabang dengan membership aktif, lalu cabang terpilih, lalu sisanya (urut nama dari server).
    final shown = <Gym>[
      ...matched.where((g) => g.id == widget.activeGymId),
      ...matched.where((g) => g.id == widget.selectedId && g.id != widget.activeGymId),
      ...matched.where((g) => g.id != widget.activeGymId && g.id != widget.selectedId),
    ];
    // Daftar pendek: sheet menyesuaikan tinggi isi. Daftar panjang: dibangun malas dan di-scroll.
    final many = shown.length > 6;
    final height = MediaQuery.of(context).size.height;

    return Padding(
      // Naik mengikuti keyboard saat mencari.
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * 0.82),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Pilih cabang',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                '${widget.gyms.length} cabang tersedia. Paket dan harga mengikuti cabang yang dipilih.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5, height: 1.35),
              ),
            ),
            if (_searchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Cari cabang atau kota...',
                    prefixIcon: const Icon(Icons.search_rounded, color: Colors.black54),
                    filled: true,
                    fillColor: const Color(0xFFF3F3F1),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            Flexible(
              child: shown.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Center(
                        child: Text(
                          'Cabang tidak ditemukan.',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: !many,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => _GymOption(
                        gym: shown[i],
                        selected: shown[i].id == widget.selectedId,
                        hasMembership: shown[i].id == widget.activeGymId,
                        onTap: () => Navigator.pop(context, shown[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GymOption extends StatelessWidget {
  final Gym gym;
  final bool selected;
  final bool hasMembership;
  final VoidCallback onTap;
  const _GymOption({
    required this.gym,
    required this.selected,
    required this.hasMembership,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final place = [gym.address, gym.city].where((e) => e.trim().isNotEmpty).join(', ');
    return Material(
      color: selected ? AppColors.limeSoft : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.lime : AppColors.line,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              NetworkThumb(
                url: gym.imageUrl,
                width: 58,
                height: 58,
                radius: 14,
                cacheWidth: 180,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gym.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined, size: 14, color: Colors.grey.shade600),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            place.isEmpty ? 'Alamat belum tersedia' : place,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.25),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (gym.rating > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, size: 15, color: Color(0xFFF5A623)),
                              const SizedBox(width: 2),
                              Text(
                                gym.rating.toStringAsFixed(1),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        if (hasMembership)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Membership aktif',
                              style: TextStyle(
                                color: AppColors.lime,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? Colors.black : Colors.transparent,
                  border: Border.all(
                    color: selected ? Colors.black : Colors.grey.shade400,
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check_rounded, size: 17, color: AppColors.lime)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
