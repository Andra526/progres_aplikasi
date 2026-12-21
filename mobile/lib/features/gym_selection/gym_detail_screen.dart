import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/network_thumb.dart';
import '../../shared/widgets/sakuga.dart';
import '../memberships/payment_dialog.dart';
import '../personal_trainers/trainer_list_screen.dart';
import 'gym.dart';

class GymDetailScreen extends StatefulWidget {
  final Gym gym;
  const GymDetailScreen({super.key, required this.gym});

  @override
  State<GymDetailScreen> createState() => _GymDetailScreenState();
}

class _GymDetailScreenState extends State<GymDetailScreen> {
  late String _hero = widget.gym.imageUrl;

  Gym get gym => widget.gym;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildHero(),
            Transform.translate(
              offset: const Offset(0, -26),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (gym.images.length > 1) SakugaEntrance(child: _gallery()),
                    SakugaEntrance(index: 1, child: _infoCard()),
                    const SakugaSection('Fasilitas'),
                    SakugaEntrance(index: 2, child: _facilities()),
                    const SakugaSection('Paket Membership'),
                    for (var i = 0; i < gym.plans.length; i++)
                      SakugaEntrance(
                        index: 3 + i,
                        child: _PlanCard(plan: gym.plans[i], gym: gym),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: ShineButton(
            label: 'Lihat Personal Trainer (${gym.trainerCount})',
            icon: Icons.sports_gymnastics,
            height: 54,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => TrainerListScreen(gymId: gym.id, gymName: gym.name),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return SizedBox(
      height: 300,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween(begin: 1.06, end: 1.0).animate(anim),
                child: child,
              ),
            ),
            child: NetworkThumb(
              key: ValueKey(_hero),
              url: _hero,
              width: double.infinity,
              height: 300,
              radius: 0,
            ),
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.75),
                  ],
                  stops: const [0, 0.4, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Align(
                alignment: Alignment.topLeft,
                child: Pressable(
                  onTap: () => Navigator.maybePop(context),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 42,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      color: AppColors.lime,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 14),
                          const SizedBox(width: 3),
                          Text('${gym.rating}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      color: Colors.white.withValues(alpha: 0.2),
                      child: Text(
                        '${gym.memberCount} member',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  gym.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gallery() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: SizedBox(
        height: 70,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: gym.images.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final url = gym.images[i];
            final on = url == _hero;
            return Pressable(
              onTap: () => setState(() => _hero = url),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutBack,
                transform: Matrix4.translationValues(0, on ? -4 : 0, 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: on ? AppColors.lime : Colors.transparent, width: 3),
                ),
                child: NetworkThumb(url: url, width: 88, height: 64, radius: 5),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _infoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line, width: 1.4),
        boxShadow: softShadow(0.05),
      ),
      child: Column(
        children: [
          _infoRow(Icons.location_on_outlined, 'Alamat', gym.address),
          const SizedBox(height: 14),
          _infoRow(Icons.access_time_rounded, 'Jam Operasional', gym.openHours),
          const SizedBox(height: 14),
          _infoRow(Icons.phone_outlined, 'Telepon', gym.phone),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 19, color: AppColors.lime),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11.5)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _facilities() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in gym.facilities)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.line, width: 1.4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(f.icon, size: 16, color: AppColors.limeDark),
                const SizedBox(width: 7),
                Text(f.label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  final GymPlan plan;
  final Gym gym;
  const _PlanCard({required this.plan, required this.gym});

  Future<void> _buy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showPaymentDialog(context, plan: plan, gymName: gym.name);
    if (ok) {
      messenger.showSnackBar(
        SnackBar(content: Text('Pembayaran berhasil! Membership ${plan.name} aktif.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = plan.isPopular;
    final fg = dark ? Colors.white : Colors.black;
    final sub = dark ? Colors.white60 : Colors.black54;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: dark
          ? blackCardDecoration(radius: 12)
          : BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line, width: 1.4),
              boxShadow: softShadow(0.05),
            ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      plan.name,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: fg),
                    ),
                    if (dark) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        color: AppColors.lime,
                        child: const Text(
                          'POPULER',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  formatRupiah(plan.price),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: dark ? AppColors.lime : fg,
                  ),
                ),
                Text('${plan.durationDays} hari', style: TextStyle(color: sub, fontSize: 12)),
                if (plan.note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(plan.note, style: TextStyle(color: sub, fontSize: 12.5, height: 1.3)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 100,
            child: ShineButton(
              label: 'Pilih',
              icon: Icons.arrow_forward_rounded,
              height: 44,
              onTap: () => _buy(context),
            ),
          ),
        ],
      ),
    );
  }
}
