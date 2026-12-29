import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../authentication/session_controller.dart';
import 'chat_history_screen.dart';
import 'chatbot_service.dart';

class _Msg {
  final String text;
  final bool fromUser;
  final bool isError;

  /// Efek mengetik hanya untuk jawaban baru dari server.
  final bool animate;
  final DateTime time;

  /// Jawaban sudah selesai tampil (tombol Salin baru muncul setelah ini).
  bool typed;

  _Msg(
    this.text, {
    required this.fromUser,
    this.isError = false,
    this.animate = false,
    DateTime? time,
  })  : time = time ?? DateTime.now(),
        typed = !animate;
}

class _Suggestion {
  final IconData icon;
  final String label;
  const _Suggestion(this.icon, this.label);
}

/// Halaman chat dengan asisten kebugaran GymFit AI (jawaban dari server).
class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen>
    with SingleTickerProviderStateMixin {
  static const _suggestions = [
    _Suggestion(Icons.local_fire_department_rounded, 'Berapa kalori saya hari ini?'),
    _Suggestion(Icons.restaurant_rounded, 'Saran makanan tinggi protein'),
    _Suggestion(Icons.fitness_center_rounded, 'Program latihan untuk pemula'),
    _Suggestion(Icons.self_improvement_rounded, 'Tips pemulihan setelah latihan'),
  ];

  final _service = ChatbotService();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _messages = [];
  late final AnimationController _pulse;
  bool _waiting = false;
  bool _hasText = false;

  /// Naik tiap "Percakapan baru" / buka riwayat agar balasan lama tidak masuk ke obrolan lain.
  int _session = 0;

  /// Percakapan yang sedang terbuka (null = chat baru yang belum tersimpan).
  String? _conversationId;
  String _title = '';
  bool _loadingConv = false;
  final ValueNotifier<bool> _showDown = ValueNotifier(false);

  bool get _started => _messages.any((m) => m.fromUser);

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
    _input.addListener(() {
      final has = _input.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
    _scroll.addListener(_onScroll);
    _messages.add(_greeting());
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final far = _scroll.position.maxScrollExtent - _scroll.offset > 260;
    if (far != _showDown.value) _showDown.value = far;
  }

  _Msg _greeting() {
    final name = firstName(session.user?.name ?? '');
    return _Msg(
      'Halo${name.isEmpty ? '' : ' $name'}! 👋 Saya GymFit AI. Tanyakan apa saja '
      'seputar latihan, pola makan, kalori, atau pemulihan.',
      fromUser: false,
    );
  }

  @override
  void dispose() {
    _pulse.dispose();
    _showDown.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _reset() {
    HapticFeedback.selectionClick();
    setState(() {
      _session++;
      _waiting = false;
      _loadingConv = false;
      _conversationId = null;
      _title = '';
      _messages
        ..clear()
        ..add(_greeting());
    });
  }

  void _jumpBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  /// Buka layar riwayat; hasilnya: buka percakapan lama atau mulai chat baru.
  Future<void> _openHistory() async {
    FocusScope.of(context).unfocus();
    final r = await Navigator.of(context).push<ChatHistoryResult>(
      MaterialPageRoute(builder: (_) => ChatHistoryScreen(currentId: _conversationId)),
    );
    if (!mounted || r == null) return;
    if (r.isNewChat) {
      _reset();
    } else {
      await _openConversation(r.openId!);
    }
  }

  /// Muat isi percakapan tersimpan lalu tampilkan; selanjutnya chat melanjutkan percakapan ini.
  Future<void> _openConversation(String id) async {
    if (id == _conversationId && _started && !_loadingConv) return; // sudah terbuka
    final mySession = ++_session;
    setState(() {
      _loadingConv = true;
      _waiting = false;
      _conversationId = id;
      _messages.clear();
    });
    try {
      final d = await _service.conversation(id);
      if (!mounted || mySession != _session) return;
      setState(() {
        _title = d.title;
        _messages
          ..clear()
          ..addAll([for (final m in d.messages) _Msg(m.text, fromUser: m.fromUser, time: m.time)]);
        _loadingConv = false;
      });
      _jumpBottom();
    } catch (e) {
      if (!mounted || mySession != _session) return;
      setState(() {
        _loadingConv = false;
        _conversationId = null;
        _title = '';
        _messages
          ..clear()
          ..add(_greeting());
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorMessage(e)), behavior: SnackBarBehavior.floating));
    }
  }

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (days <= 0) return 'Hari ini';
    if (days == 1) return 'Kemarin';
    const bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${d.day} ${bulan[d.month - 1]} ${d.year}';
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _waiting) return;
    HapticFeedback.lightImpact();
    final mySession = _session;
    setState(() {
      _messages.add(_Msg(text, fromUser: true));
      _input.clear();
      _waiting = true;
    });
    _toBottom();
    var failed = false;
    String reply;
    ChatReply? answer;
    try {
      // Konteks percakapan dibaca server dari riwayat; app cukup mengirim id percakapan.
      answer = await _service.ask(text, conversationId: _conversationId);
      reply = answer.reply;
    } catch (e) {
      failed = true;
      reply = errorMessage(e);
    }
    if (!mounted || mySession != _session) return;
    setState(() {
      if (answer != null) {
        _conversationId = answer.conversationId ?? _conversationId;
        if (answer.title.isNotEmpty) _title = answer.title;
      } else if (reply.contains('Percakapan tidak ditemukan')) {
        // Percakapan sudah dihapus di tempat lain: "Coba lagi" akan memulai chat baru.
        _conversationId = null;
        _title = '';
      }
      _messages.add(_Msg(reply, fromUser: false, isError: failed, animate: !failed));
      _waiting = false;
    });
    _toBottom();
  }

  /// Hapus pesan galat + pertanyaan terakhir, lalu kirim ulang pertanyaan itu.
  void _retry() {
    if (_waiting || _messages.length < 2) return;
    final last = _messages.last;
    if (!last.isError) return;
    final question = _messages[_messages.length - 2];
    if (!question.fromUser) return;
    setState(() {
      _messages.removeRange(_messages.length - 2, _messages.length);
    });
    _send(question.text);
  }

  void _copy(String text) {
    HapticFeedback.mediumImpact();
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Jawaban disalin'),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
  }

  String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  // ----------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _appBar(),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  children: [
                    if (_loadingConv)
                      const _SkeletonChat()
                    else ...[
                      for (var i = 0; i < _messages.length; i++) ...[
                        if (_started && (i == 0 || !_sameDay(_messages[i - 1].time, _messages[i].time)))
                          _DayChip(label: _dayLabel(_messages[i].time)),
                        _Enter(
                          key: ObjectKey(_messages[i]),
                          child: _messages[i].fromUser
                              ? _userBubble(_messages[i])
                              : _aiRow(_messages[i], i == _messages.length - 1),
                        ),
                      ],
                      if (!_started) _suggestionGrid(),
                      if (_waiting) const _Enter(child: _TypingRow()),
                    ],
                  ],
                ),
                Positioned(
                  right: 16,
                  bottom: 10,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _showDown,
                    builder: (context, show, child) => IgnorePointer(
                      ignoring: !show,
                      child: AnimatedScale(
                        scale: show ? 1 : 0,
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutBack,
                        child: child,
                      ),
                    ),
                    child: Material(
                      color: Colors.white,
                      elevation: 3,
                      shape: const CircleBorder(side: BorderSide(color: AppColors.line)),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _toBottom,
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_started && !_loadingConv) _chipsRow(),
          _inputBar(),
        ],
      ),
    );
  }

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Colors.black,
      titleSpacing: 0,
      shape: const Border(bottom: BorderSide(color: AppColors.line)),
      title: Row(
        children: [
          _AiAvatar(size: 40, pulse: _pulse),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'GymFit AI',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Row(
                    key: ValueKey(_waiting),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _waiting ? Colors.orange : const Color(0xFF22A34A),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                        _waiting
                            ? 'Sedang mengetik…'
                            : (_title.isNotEmpty ? _title : 'Asisten kebugaran • Online'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: _waiting ? Colors.orange.shade800 : const Color(0xFF22A34A),
                        ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Riwayat chat',
          icon: const Icon(Icons.history_rounded),
          onPressed: _openHistory,
        ),
        IconButton(
          tooltip: 'Chat baru',
          icon: const Icon(Icons.add_comment_outlined),
          onPressed: (_started || _conversationId != null) ? _reset : null,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _userBubble(_Msg m) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0E0E0E), Color(0xFF2A2A2A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(6),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              m.text,
              style: const TextStyle(fontSize: 15.5, height: 1.4, color: Colors.white),
            ),
            const SizedBox(height: 5),
            Text(
              _hm(m.time),
              style: const TextStyle(fontSize: 11, color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aiRow(_Msg m, bool isLast) {
    final maxW = MediaQuery.of(context).size.width * 0.9;
    final textStyle = TextStyle(
      fontSize: 15.5,
      height: 1.45,
      color: m.isError ? const Color(0xFFB3261E) : Colors.black87,
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: _AiAvatar(size: 28),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: GestureDetector(
                onLongPress: m.isError ? null : () => _copy(m.text),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  decoration: BoxDecoration(
                    color: m.isError ? const Color(0xFFFFEDED) : Colors.white,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                      bottomLeft: Radius.circular(6),
                      bottomRight: Radius.circular(20),
                    ),
                    border: Border.all(
                      color: m.isError ? const Color(0xFFF5C2C0) : AppColors.line,
                    ),
                    boxShadow: softShadow(0.04),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (m.isError)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: Color(0xFFB3261E),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(child: Text(m.text, style: textStyle)),
                          ],
                        )
                      else
                        _AnswerText(
                          text: m.text,
                          style: textStyle,
                          animate: m.animate,
                          onDone: () {
                            if (mounted) setState(() => m.typed = true);
                          },
                        ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (m.isError && isLast && !_waiting)
                            Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: InkWell(
                                onTap: _retry,
                                borderRadius: BorderRadius.circular(8),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.refresh_rounded, size: 15, color: Color(0xFFB3261E)),
                                    SizedBox(width: 4),
                                    Text(
                                      'Coba lagi',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFB3261E),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (!m.isError && m.typed)
                            Padding(
                              padding: const EdgeInsets.only(right: 14),
                              child: InkWell(
                                onTap: () => _copy(m.text),
                                borderRadius: BorderRadius.circular(8),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.content_copy_rounded, size: 14, color: Colors.grey.shade600),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Salin',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Text(
                            _hm(m.time),
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kartu saran pertanyaan, tampil di awal percakapan dengan efek muncul bergantian.
  Widget _suggestionGrid() {
    final w = (MediaQuery.of(context).size.width - 32 - 10) / 2;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Coba tanyakan',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.black54),
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < _suggestions.length; i++)
                _Enter(
                  duration: Duration(milliseconds: 360 + i * 110),
                  child: SizedBox(
                    width: w,
                    child: _suggestionCard(_suggestions[i]),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _suggestionCard(_Suggestion s) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _send(s.label),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
            boxShadow: softShadow(0.04),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.limeSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(s.icon, size: 19, color: Colors.black87),
              ),
              const SizedBox(height: 10),
              Text(
                s.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipsRow() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _suggestions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => ActionChip(
          avatar: Icon(_suggestions[i].icon, size: 16, color: Colors.black87),
          label: Text(_suggestions[i].label, style: const TextStyle(fontSize: 13)),
          backgroundColor: Colors.white,
          side: const BorderSide(color: AppColors.line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          onPressed: _waiting ? null : () => _send(_suggestions[i].label),
        ),
      ),
    );
  }

  Widget _inputBar() {
    final active = _hasText && !_waiting;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: AppColors.line),
                  boxShadow: softShadow(0.05),
                ),
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) =>
                      currentLength > 850
                          ? Padding(
                              padding: const EdgeInsets.only(right: 14),
                              child: Text(
                                '$currentLength/$maxLength',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            )
                          : null,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'Tanya seputar latihan & nutrisi...',
                    hintStyle: TextStyle(color: Colors.grey.shade600, fontSize: 15),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            AnimatedScale(
              scale: active ? 1 : 0.92,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              child: GestureDetector(
                onTap: active ? _send : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: active ? Colors.black : const Color(0xFFD9D9D9),
                    shape: BoxShape.circle,
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: AppColors.lime.withValues(alpha: 0.45),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    Icons.send_rounded,
                    color: active ? AppColors.lime : Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- komponen

/// Avatar GymFit AI: lingkaran hitam + percik lime. Bila [pulse] diberikan,
/// ada cincin lime yang membesar dan memudar.
class _AiAvatar extends StatelessWidget {
  final double size;
  final Animation<double>? pulse;
  const _AiAvatar({required this.size, this.pulse});

  @override
  Widget build(BuildContext context) {
    final core = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle),
      child: Icon(Icons.auto_awesome, color: AppColors.lime, size: size * 0.5),
    );
    final p = pulse;
    if (p == null) return core;
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: p,
        builder: (context, child) {
          final ring = size * (1 + 0.45 * p.value);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: ring,
                height: ring,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.lime.withValues(alpha: 0.4 * (1 - p.value)),
                ),
              ),
              child!,
            ],
          );
        },
        child: core,
      ),
    );
  }
}

/// Efek muncul: memudar masuk + naik sedikit + membesar halus.
class _Enter extends StatelessWidget {
  final Widget child;
  final Duration duration;
  const _Enter({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 320),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, (1 - v) * 14),
          child: Transform.scale(scale: 0.97 + 0.03 * v, child: child),
        ),
      ),
      child: child,
    );
  }
}

/// Satu blok teks jawaban: paragraf, subjudul, atau butir daftar.
class _Block {
  final String label; // '' = bukan butir; '•' atau '1.'
  final String body;
  final bool heading;
  final double gapBefore;
  const _Block(this.label, this.body, this.heading, this.gapBefore);
  int get length => body.characters.length;
}

/// Jawaban dengan susunan rapi: butir dan daftar bernomor diberi indentasi gantung,
/// baris pendek berakhiran ":" jadi subjudul. Bisa tampil huruf demi huruf (efek ketik);
/// tata letak sudah final sejak awal (bagian yang belum muncul transparan), jadi tidak bergeser.
/// Ketuk saat mengetik untuk melewati efek.
class _AnswerText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final bool animate;
  final VoidCallback? onDone;
  const _AnswerText({
    required this.text,
    required this.style,
    this.animate = false,
    this.onDone,
  });

  @override
  State<_AnswerText> createState() => _AnswerTextState();
}

class _AnswerTextState extends State<_AnswerText> {
  static final _item = RegExp(r'^(•|[-*]|\d{1,2}[.)])\s+(.*)$');

  late final List<_Block> _blocks = _parse(widget.text);
  late final int _total = _blocks.fold<int>(0, (sum, b) => sum + b.length);
  int _shown = 0;
  Timer? _timer;

  static List<_Block> _parse(String text) {
    final blocks = <_Block>[];
    var gap = 0.0;
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) {
        gap = 10;
        continue;
      }
      final m = _item.firstMatch(line);
      final isList = m != null;
      final label = isList ? (RegExp(r'^\d').hasMatch(m.group(1)!) ? m.group(1)! : '•') : '';
      final body = isList ? m.group(2)! : line;
      final heading = !isList && body.endsWith(':') && body.length <= 60;
      final before = blocks.isEmpty ? 0.0 : (gap > 0 ? gap : (isList ? 5.0 : 6.0));
      blocks.add(_Block(label, body, heading, before));
      gap = 0;
    }
    if (blocks.isEmpty) blocks.add(_Block('', text, false, 0));
    return blocks;
  }

  @override
  void initState() {
    super.initState();
    if (!widget.animate || _total == 0) {
      _shown = _total;
      return;
    }
    final step = (_total / 200).ceil().clamp(2, 14).toInt();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _shown = math.min(_total, _shown + step));
      if (_shown >= _total) {
        t.cancel();
        widget.onDone?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _skip() {
    _timer?.cancel();
    setState(() => _shown = _total);
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final done = _shown >= _total;
    var offset = 0;
    final children = <Widget>[];
    for (final b in _blocks) {
      final revealed = (_shown - offset).clamp(0, b.length).toInt();
      offset += b.length;
      children.add(Padding(padding: EdgeInsets.only(top: b.gapBefore), child: _block(b, revealed, done)));
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: done ? null : _skip,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _block(_Block b, int revealed, bool done) {
    final base = b.heading ? widget.style.copyWith(fontWeight: FontWeight.w800) : widget.style;
    final chars = b.body.characters;
    final text = done || revealed >= b.length
        ? Text(b.body, style: base)
        : Text.rich(
            TextSpan(
              style: base,
              children: [
                TextSpan(text: chars.take(revealed).toString()),
                TextSpan(
                  text: chars.skip(revealed).toString(),
                  style: const TextStyle(color: Colors.transparent),
                ),
              ],
            ),
          );
    if (b.label.isEmpty) return text;
    final hidden = !done && revealed == 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: b.label == '•' ? 16 : 26,
          child: Text(
            b.label,
            style: base.copyWith(
              fontWeight: FontWeight.w800,
              color: hidden ? Colors.transparent : null,
            ),
          ),
        ),
        Expanded(child: text),
      ],
    );
  }
}

/// Penanda tanggal di antara pesan ("Hari ini", "Kemarin", "17 Des 2026").
class _DayChip extends StatelessWidget {
  final String label;
  const _DayChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFEDEDEA),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.grey.shade700),
          ),
        ),
      ),
    );
  }
}

/// Kerangka balon chat berdenyut saat percakapan lama sedang dimuat.
class _SkeletonChat extends StatefulWidget {
  const _SkeletonChat();

  @override
  State<_SkeletonChat> createState() => _SkeletonChatState();
}

class _SkeletonChatState extends State<_SkeletonChat> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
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
        final tone = Color.lerp(const Color(0xFFE9E9E6), const Color(0xFFF4F4F2), _c.value)!;
        Widget bubble(double w, double h, bool right) => Align(
          alignment: right ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: w,
            height: h,
            margin: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(20)),
          ),
        );
        return Column(
          children: [
            bubble(200, 46, true),
            bubble(290, 120, false),
            bubble(170, 44, true),
            bubble(260, 90, false),
          ],
        );
      },
    );
  }
}

/// Baris "sedang mengetik": avatar + tiga titik yang memantul.
class _TypingRow extends StatelessWidget {
  const _TypingRow();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: _AiAvatar(size: 28),
          ),
          const SizedBox(width: 8),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(6),
                bottomRight: Radius.circular(20),
              ),
              border: Border.all(color: AppColors.line),
              boxShadow: softShadow(0.04),
            ),
            child: const _BouncingDots(),
          ),
        ],
      ),
    );
  }
}

class _BouncingDots extends StatefulWidget {
  const _BouncingDots();

  @override
  State<_BouncingDots> createState() => _BouncingDotsState();
}

class _BouncingDotsState extends State<_BouncingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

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
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Builder(
                builder: (context) {
                  final t = (_c.value + i * 0.16) % 1.0;
                  final bounce = math.sin(t * math.pi);
                  return Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    transform: Matrix4.translationValues(0, -5 * bounce, 0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.25 + 0.5 * bounce),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
