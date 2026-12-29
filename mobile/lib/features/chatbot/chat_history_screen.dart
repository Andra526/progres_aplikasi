import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_error_view.dart';
import 'chatbot_service.dart';

/// Hasil layar riwayat: buka percakapan tertentu, atau mulai percakapan baru.
class ChatHistoryResult {
  final String? openId;
  const ChatHistoryResult.open(String id) : openId = id;
  const ChatHistoryResult.newChat() : openId = null;
  bool get isNewChat => openId == null;
}

/// Daftar riwayat chat GymFit AI: dikelompokkan per hari, bisa dicari,
/// geser ke kiri untuk menghapus, tarik ke bawah untuk menyegarkan.
class ChatHistoryScreen extends StatefulWidget {
  /// Percakapan yang sedang terbuka di layar chat (disorot di daftar).
  final String? currentId;
  const ChatHistoryScreen({super.key, this.currentId});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  static const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

  final _service = ChatbotService();
  List<ChatConversation>? _items;
  String? _error;
  String _query = '';
  bool _currentDeleted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _error = null);
    try {
      final list = await _service.conversations();
      if (!mounted) return;
      setState(() => _items = list);
    } catch (e) {
      if (!mounted) return;
      if (_items == null) setState(() => _error = errorMessage(e));
    }
  }

  /// Tutup layar; bila percakapan yang sedang terbuka sudah dihapus, layar chat dikosongkan.
  void _close([ChatHistoryResult? result]) {
    Navigator.pop(context, result ?? (_currentDeleted ? const ChatHistoryResult.newChat() : null));
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
  }

  /// Hapus satu percakapan (dipanggil setelah konfirmasi geser). Mengembalikan true bila berhasil.
  Future<bool> _delete(ChatConversation c) async {
    try {
      await _service.deleteConversation(c.id);
      if (!mounted) return false;
      HapticFeedback.mediumImpact();
      if (c.id == widget.currentId) _currentDeleted = true;
      return true;
    } catch (e) {
      if (mounted) _snack(errorMessage(e));
      return false;
    }
  }

  Future<void> _clearAll() async {
    final ok = await _confirm(
      'Hapus semua riwayat?',
      'Semua percakapan dengan GymFit AI akan dihapus dan tidak bisa dikembalikan.',
      'Hapus semua',
    );
    if (!ok) return;
    try {
      await _service.clearConversations();
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      if (widget.currentId != null) _currentDeleted = true;
      setState(() => _items = []);
    } catch (e) {
      if (mounted) _snack(errorMessage(e));
    }
  }

  // ----------------------------------------------------------------- pengelompokan

  String _group(DateTime at) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = today.difference(DateTime(at.year, at.month, at.day)).inDays;
    if (days <= 0) return 'Hari ini';
    if (days == 1) return 'Kemarin';
    if (days <= 7) return '7 hari terakhir';
    return 'Lebih lama';
  }

  String _when(DateTime at) {
    final g = _group(at);
    if (g == 'Hari ini') {
      return '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    }
    if (g == 'Kemarin') return 'Kemarin';
    return '${at.day} ${_bulan[at.month - 1]}';
  }

  // ----------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          foregroundColor: Colors.black,
          shape: const Border(bottom: BorderSide(color: AppColors.line)),
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _close),
          title: const Text('Riwayat chat', style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (items != null && items.isNotEmpty)
              IconButton(
                tooltip: 'Hapus semua',
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: _clearAll,
              ),
            const SizedBox(width: 4),
          ],
        ),
        body: _body(items),
      ),
    );
  }

  Widget _body(List<ChatConversation>? items) {
    if (_error != null) return AppErrorView(message: _error!, onRetry: _load);
    if (items == null) return const _HistorySkeleton();

    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? items
        : items.where((c) => c.title.toLowerCase().contains(q) || c.preview.toLowerCase().contains(q)).toList();

    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          _newChatCard(),
          if (items.length > 6) ...[const SizedBox(height: 12), _searchField()],
          const SizedBox(height: 6),
          if (items.isEmpty)
            _emptyState()
          else if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text('Tidak ada percakapan yang cocok.', style: TextStyle(color: Colors.grey.shade600)),
              ),
            )
          else
            ..._sections(shown),
        ],
      ),
    );
  }

  Widget _newChatCard() {
    return _FadeIn(
      child: Material(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _close(const ChatHistoryResult.newChat()),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(Icons.add_comment_rounded, color: Colors.black),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Mulai chat baru',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, color: Colors.black),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _searchField() {
    return TextField(
      onChanged: (v) => setState(() => _query = v),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari percakapan...',
        prefixIcon: const Icon(Icons.search_rounded, color: Colors.black54),
        filled: true,
        fillColor: Colors.white,
        contentPadding: EdgeInsets.zero,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.black87),
        ),
      ),
    );
  }

  List<Widget> _sections(List<ChatConversation> list) {
    final out = <Widget>[];
    String? current;
    var i = 0;
    for (final c in list) {
      final g = _group(c.updatedAt);
      if (g != current) {
        current = g;
        out.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Text(
              g,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.grey.shade600),
            ),
          ),
        );
      }
      out.add(_tile(c, i++));
    }
    return out;
  }

  Widget _tile(ChatConversation c, int index) {
    final selected = c.id == widget.currentId;
    return _FadeIn(
      delay: Duration(milliseconds: 40 * (index > 8 ? 8 : index)),
      child: Dismissible(
        key: ValueKey(c.id),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) async {
          final ok = await _confirm('Hapus percakapan?', '"${c.title}" akan dihapus dari riwayat.', 'Hapus');
          if (!ok) return false;
          return _delete(c);
        },
        onDismissed: (_) => setState(() => _items?.removeWhere((x) => x.id == c.id)),
        background: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.only(right: 22),
          alignment: Alignment.centerRight,
          decoration: BoxDecoration(color: const Color(0xFFB3261E), borderRadius: BorderRadius.circular(18)),
          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: selected ? AppColors.limeSoft : Colors.white,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _close(ChatHistoryResult.open(c.id)),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected ? AppColors.lime : AppColors.line,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selected ? AppColors.lime : AppColors.limeSoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.chat_bubble_outline_rounded, size: 19, color: Colors.black87),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            c.preview.isEmpty ? '—' : '${c.lastFromUser ? 'Kamu: ' : ''}${c.preview}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, height: 1.3, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(_when(c.updatedAt), style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 48, 12, 0),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(color: AppColors.limeSoft, shape: BoxShape.circle),
            child: const Icon(Icons.forum_outlined, size: 38, color: Colors.black87),
          ),
          const SizedBox(height: 18),
          const Text('Belum ada riwayat', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Percakapanmu dengan GymFit AI akan tersimpan di sini, jadi bisa dilanjutkan kapan saja.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// Efek muncul: memudar masuk sambil naik sedikit (bisa diberi jeda untuk berurutan).
class _FadeIn extends StatelessWidget {
  final Widget child;
  final Duration delay;
  const _FadeIn({required this.child, this.delay = Duration.zero});

  @override
  Widget build(BuildContext context) {
    final total = const Duration(milliseconds: 320) + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 12), child: child),
      ),
      child: child,
    );
  }
}

/// Kerangka berdenyut saat daftar sedang dimuat.
class _HistorySkeleton extends StatefulWidget {
  const _HistorySkeleton();

  @override
  State<_HistorySkeleton> createState() => _HistorySkeletonState();
}

class _HistorySkeletonState extends State<_HistorySkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final tone = Color.lerp(const Color(0xFFEDEDEA), const Color(0xFFF7F7F5), _c.value)!;
        Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(6)),
        );
        return ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Container(height: 54, decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(18))),
            const SizedBox(height: 22),
            for (var i = 0; i < 5; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    Container(width: 40, height: 40, decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(13))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [bar(150, 13), const SizedBox(height: 8), bar(double.infinity, 11)],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
