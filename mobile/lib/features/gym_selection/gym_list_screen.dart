import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../shared/widgets/mascot.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/async_builder.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/network_thumb.dart';
import '../../shared/widgets/sakuga.dart';
import 'gym.dart';
import 'gym_detail_screen.dart';
import 'gym_repository.dart';

class GymListScreen extends StatefulWidget {
  const GymListScreen({super.key});

  @override
  State<GymListScreen> createState() => _GymListScreenState();
}

class _GymListScreenState extends State<GymListScreen> {
  final _repo = GymRepository();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          _header(),
          Expanded(
            child: AsyncBuilder<List<Gym>>(
              loader: () => _repo.list(),
              builder: (context, all, reload) {
                final q = _query.toLowerCase();
                final gyms = all
                    .where(
                      (g) => g.name.toLowerCase().contains(q) || g.city.toLowerCase().contains(q),
                    )
                    .toList();
                if (gyms.isEmpty) {
                  return const EmptyState(
                    icon: Icons.location_off_outlined,
                    title: 'Cabang tidak ditemukan.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    GymRepository.invalidate();
                    reload();
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    itemCount: gyms.length + 1,
                    itemBuilder: (context, i) => i == gyms.length
                        ? const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: MascotTip(
                              pose: MascotPose.minum,
                              message: 'Pilih cabang yang paling dekat dari rumah atau kantor, biar makin rajin ke gym!',
                            ),
                          )
                        : SakugaEntrance(
                            index: math.min(i, 4),
                            child: _GymCard(gym: gyms[i]),
                          ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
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
            Positioned(
              right: -50,
              top: -50,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.lime.withValues(alpha: 0.16),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cabang GymFit',
                      style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Temukan gym terdekat dan pilih paket membership.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (value) => setState(() => _query = value),
                      cursorColor: Colors.black,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'Cari cabang atau kota...',
                        hintStyle: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w400),
                        prefixIcon: const Icon(Icons.search_rounded, color: Colors.black54),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(color: AppColors.lime, width: 2.2),
                        ),
                      ),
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

class _GymCard extends StatelessWidget {
  final Gym gym;
  const _GymCard({required this.gym});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Pressable(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => GymDetailScreen(gym: gym)),
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line, width: 1.4),
            boxShadow: softShadow(0.07),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  NetworkThumb(url: gym.imageUrl, width: double.infinity, height: 160, radius: 0),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.45)],
                            stops: const [0.55, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (gym.city.isNotEmpty)
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        color: AppColors.lime,
                        child: Text(
                          gym.city.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, color: AppColors.lime, size: 15),
                          const SizedBox(width: 4),
                          Text(
                            '${gym.rating}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gym.name,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    _meta(Icons.location_on_outlined, gym.address),
                    const SizedBox(height: 4),
                    _meta(Icons.access_time_rounded, gym.openHours),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final f in gym.facilities.take(3)) _chip(f.label),
                        if (gym.facilities.length > 3) _chip('+${gym.facilities.length - 3}'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 15, color: Colors.black54),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.black54, fontSize: 12.5),
          ),
        ),
      ],
    );
  }

  Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.limeSoft,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.limeDark, width: 1.1),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}
