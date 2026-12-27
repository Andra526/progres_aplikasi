import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../bookings/pt_session_management_screen.dart';
import '../client_goals/pt_clients_tab.dart';
import '../profile/pt_profile_screen.dart';
import '../schedules/pt_schedule_screen.dart';
import 'pt_home_tab.dart';

/// Kerangka dashboard Personal Trainer dengan 5 tab.
class PtDashboardScreen extends StatefulWidget {
  const PtDashboardScreen({super.key});

  @override
  State<PtDashboardScreen> createState() => _PtDashboardScreenState();
}

class _PtDashboardScreenState extends State<PtDashboardScreen> {
  int _currentIndex = 0;

  /// Tab yang sudah pernah dibuka dipertahankan, jadi berpindah tab tidak memuat ulang data.
  final Set<int> _visited = {0};

  void _goToTab(int index) {
    setState(() {
      _currentIndex = index;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabs = [
      PtHomeTab(onNavigate: _goToTab),
      const PtClientsTab(),
      const PtSessionManagementScreen(),
      const PtScheduleScreen(),
      const PtProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          for (var i = 0; i < tabs.length; i++)
            _visited.contains(i) ? tabs[i] : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                _navItem(0, Icons.dashboard_outlined, Icons.dashboard, 'Dashboard'),
                _navItem(1, Icons.group_outlined, Icons.group, 'Klien'),
                _navItem(2, Icons.fitness_center_outlined, Icons.fitness_center, 'Sesi'),
                _navItem(3, Icons.calendar_today_outlined, Icons.calendar_today, 'Jadwal'),
                _navItem(4, Icons.person_outline, Icons.person, 'Profil'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, IconData activeIcon, String label) {
    final selected = _currentIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () => _goToTab(index),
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
                  color: selected ? Colors.black : Colors.grey, size: 22),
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
