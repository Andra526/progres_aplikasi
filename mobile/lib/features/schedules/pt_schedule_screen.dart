import 'package:flutter/material.dart';

import '../../shared/widgets/async_builder.dart';
import '../bookings/booking.dart';
import '../bookings/booking_repository.dart';
import '../bookings/goal_type.dart';
import '../bookings/pt_session_management_screen.dart';
import '../training_sessions/pt_session_report_screen.dart';
import 'pt_slot_manager_screen.dart';

const _bulanPanjang = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
const _hariPendek = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Tab "Jadwal" untuk PT: ringkasan minggu ini, pilih hari, daftar sesi hari itu.
class PtScheduleScreen extends StatelessWidget {
  const PtScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncBuilder<List<Booking>>(
      loader: () => BookingRepository().forTrainer(),
      builder: (context, bookings, reload) =>
          _ScheduleBody(bookings: bookings, reload: reload),
    );
  }
}

class _ScheduleBody extends StatefulWidget {
  final List<Booking> bookings;
  final VoidCallback reload;
  const _ScheduleBody({required this.bookings, required this.reload});

  @override
  State<_ScheduleBody> createState() => _ScheduleBodyState();
}

class _ScheduleBodyState extends State<_ScheduleBody> {
  late DateTime _selected = _dateOnly(DateTime.now());

  DateTime get _monday {
    final today = _dateOnly(DateTime.now());
    return today.subtract(Duration(days: today.weekday - 1));
  }

  bool _isSession(Booking b) =>
      b.status == 'ACCEPTED' || b.status == 'COMPLETED';

  List<Booking> _sessionsOn(DateTime day) {
    final list = widget.bookings
        .where((b) => _isSession(b) && _dateOnly(b.scheduledAt) == day)
        .toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return list;
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) widget.reload();
  }

  Future<void> _start(Booking b) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PtSessionReportScreen(booking: b)),
    );
    if (saved == true && mounted) widget.reload();
  }

  @override
  Widget build(BuildContext context) {
    final monday = _monday;
    final week = List.generate(7, (i) => monday.add(Duration(days: i)));
    final weekSessions = widget.bookings
        .where((b) =>
            _isSession(b) &&
            !_dateOnly(b.scheduledAt).isBefore(monday) &&
            _dateOnly(b.scheduledAt).isBefore(monday.add(const Duration(days: 7))))
        .toList();
    final done = weekSessions.where((b) => b.status == 'COMPLETED').length;
    final total = weekSessions.length;
    final pending = widget.bookings.where((b) => b.status == 'PENDING').length;
    final daySessions = _sessionsOn(_selected);
    final today = _dateOnly(DateTime.now());

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => widget.reload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
            children: [
              _header(pending),
              const SizedBox(height: 20),
              _weekCard(done, total),
              const SizedBox(height: 20),
              _weekStrip(week, today),
              const SizedBox(height: 22),
              Text(
                _selected == today
                    ? 'Sesi Hari Ini (${daySessions.length})'
                    : 'Sesi ${_selected.day} ${_bulanPanjang[_selected.month - 1]} (${daySessions.length})',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              if (daySessions.isEmpty) _emptyDay() else ...daySessions.map(_sessionCard),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(int pending) {
    final now = DateTime.now();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Jadwal Sesi',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('${_bulanPanjang[now.month - 1]} ${now.year}',
                  style: const TextStyle(color: Colors.grey, fontSize: 16)),
            ],
          ),
        ),
        _squareButton(
          icon: Icons.mark_email_unread_outlined,
          badge: pending,
          tooltip: 'Request sesi',
          onTap: () => _push(const PtSessionManagementScreen()),
        ),
        const SizedBox(width: 10),
        _squareButton(
          icon: Icons.edit_calendar_outlined,
          tooltip: 'Atur slot ketersediaan',
          onTap: () => _push(const PtSlotManagerScreen()),
        ),
      ],
    );
  }

  Widget _squareButton({
    required IconData icon,
    required VoidCallback onTap,
    String? tooltip,
    int badge = 0,
  }) {
    return Tooltip(
      message: tooltip ?? '',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Icon(icon, color: Colors.black87),
            ),
            if (badge > 0)
              Positioned(
                right: -4,
                top: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badge > 9 ? '9+' : '$badge',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _weekCard(int done, int total) {
    final progress = total == 0 ? 0.0 : done / total;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Sesi Minggu Ini',
                        style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 6),
                    Text('$done / $total selesai',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const Icon(Icons.event_available, color: Color(0xFFFFC107), size: 44),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation(Color(0xFFFFC107)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _weekStrip(List<DateTime> week, DateTime today) {
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _dayChip(week[i], _hariPendek[i], today)),
        ],
      ],
    );
  }

  Widget _dayChip(DateTime day, String label, DateTime today) {
    final selected = day == _selected;
    final has = _sessionsOn(day).isNotEmpty;
    final isToday = day == today;
    return InkWell(
      onTap: () => setState(() => _selected = day),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? Colors.black : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? Colors.black
                : (isToday ? Colors.black45 : Colors.grey.shade200),
          ),
        ),
        child: Column(
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12, color: selected ? Colors.white70 : Colors.grey)),
            const SizedBox(height: 6),
            Text('${day.day}',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: selected ? Colors.white : Colors.black87)),
            const SizedBox(height: 6),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: !has
                    ? Colors.transparent
                    : (selected ? const Color(0xFFFFC107) : const Color(0xFF3B82F6)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyDay() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(Icons.event_busy_outlined, size: 40, color: Colors.grey.shade400),
          const SizedBox(height: 10),
          const Text('Tidak ada sesi di hari ini',
              style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _sessionCard(Booking b) {
    final end = b.scheduledAt.add(Duration(minutes: b.durationMin));
    final finished = b.status == 'COMPLETED' || b.hasReport;
    final goal = b.customGoal.isNotEmpty ? b.customGoal : goalTypeOf(b.goalType).label;
    final subtitle = b.note.isNotEmpty ? '$goal • ${b.note}' : '$goal • ${b.durationMin} menit';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: finished ? const Color(0xFF22C55E) : const Color(0xFF3B82F6),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${_hhmm(b.scheduledAt)} - ${_hhmm(end)}',
                      style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(b.clientName,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.grey, fontSize: 14)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            finished
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text('Selesai',
                        style: TextStyle(
                            color: Color(0xFF15803D), fontWeight: FontWeight.w600)),
                  )
                : FilledButton(
                    onPressed: () => _start(b),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Mulai',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
          ],
        ),
      ),
    );
  }
}
