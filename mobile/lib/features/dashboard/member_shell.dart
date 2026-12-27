import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../exercises/exercises_screen.dart';
import '../food_scan/food_scan_screen.dart';
import '../gym_selection/gym_list_screen.dart';
import '../profile/member_profile_screen.dart';
import 'member_home_screen.dart';
import 'tab_signals.dart';

/// Kerangka halaman utama Member: 4 tab dan tombol Scan di tengah (ala QRIS).
class MemberShell extends StatefulWidget {
  const MemberShell({super.key});

  @override
  State<MemberShell> createState() => _MemberShellState();
}

class _MemberShellState extends State<MemberShell> {
  int _currentIndex = 0;

  /// Tab yang sudah pernah dibuka. Tab dibuat saat pertama dibuka lalu dipertahankan,
  /// jadi berpindah tab tidak memuat ulang data dari awal.
  final Set<int> _visited = {0};

  void _select(int index) {
    if (index == _currentIndex) return;
    setState(() {
      // Kembali ke Beranda: segarkan diam-diam (tanpa layar loading).
      if (index == 0) homeRefresh.value++;
      _currentIndex = index;
      _visited.add(index);
    });
    memberTab.value = index;
  }

  void _goHome() => _select(0);

  void _openScan() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FoodScanScreen()),
    );
  }

  late final List<Widget> _screens = [
    const MemberHomeScreen(),
    ExercisesScreen(onBack: _goHome),
    const GymListScreen(),
    const MemberProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    // Tombol back sistem: dari tab lain kembali ke Beranda dulu.
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goHome();
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: [
            for (var i = 0; i < _screens.length; i++)
              _visited.contains(i) ? _screens[i] : const SizedBox.shrink(),
          ],
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        floatingActionButton: SizedBox(
          width: 64,
          height: 64,
          child: FloatingActionButton(
            heroTag: 'scan',
            onPressed: _openScan,
            backgroundColor: AppColors.lime,
            foregroundColor: Colors.black,
            elevation: 6,
            shape: const CircleBorder(),
            tooltip: 'Scan makanan',
            child: const Icon(Icons.qr_code_scanner, size: 30),
          ),
        ),
        bottomNavigationBar: BottomAppBar(
          color: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 8,
          height: 68,
          padding: EdgeInsets.zero,
          shape: const CircularNotchedRectangle(),
          notchMargin: 8,
          child: Row(
            children: [
              _item(0, Icons.home_outlined, Icons.home, 'Beranda'),
              _item(1, Icons.fitness_center_outlined, Icons.fitness_center, 'Latihan'),
              const Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text('Scan',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
              _item(2, Icons.location_city_outlined, Icons.location_city, 'Gym'),
              _item(3, Icons.person_outline, Icons.person, 'Profil'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int index, IconData icon, IconData activeIcon, String label) {
    final selected = _currentIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () => _select(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? AppColors.lime : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(selected ? activeIcon : icon,
                  color: selected ? Colors.black : Colors.grey, size: 24),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? Colors.black : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
