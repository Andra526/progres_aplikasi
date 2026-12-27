import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../authentication/session_controller.dart';
import 'chatbot_service.dart';

class _Msg {
  final String text;
  final bool fromUser;
  final bool isError;

  /// Efek mengetik hanya untuk jawaban baru dari server.
  final bool animate;
  final DateTime time;

  _Msg(
    this.text, {
    required this.fromUser,
    this.isError = false,
    this.animate = false,
  }) : time = DateTime.now();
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

  /// Naik tiap "Percakapan baru" agar balasan lama tidak masuk ke obrolan baru.
  int _session = 0;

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
    _messages.add(_greeting());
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
      _messages
        ..clear()
        ..add(_greeting());
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _waiting) return;
    HapticFeedback.lightImpact();
    // Riwayat dikirim sebagai konteks (tanpa sapaan awal dan pesan galat, maksimal 8 terakhir).
    final history = [
      for (final m in _messages.skip(1))
        if (!m.isError) ChatTurn(fromUser: m.fromUser, text: m.text),
    ];
    final recent = history.length > 8 ? history.sublist(history.length - 8) : history;
    final mySession = _session;
    setState(() {
      _messages.add(_Msg(text, fromUser: true));
      _input.clear();
      _waiting = true;
    });
    _toBottom();
    var failed = false;
    String reply;
    try {
      reply = await _service.ask(text, history: recent);
    } catch (e) {
      failed = true;
      reply = errorMessage(e);
    }
    if (!mounted || mySession != _session) return;
    setState(() {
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
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              children: [
                for (var i = 0; i < _messages.length; i++)
                  _Enter(
                    key: ObjectKey(_messages[i]),
                    child: _messages[i].fromUser
                        ? _userBubble(_messages[i])
                        : _aiRow(_messages[i], i == _messages.length - 1),
                  ),
                if (!_started) _suggestionGrid(),
                if (_waiting) const _Enter(child: _TypingRow()),
              ],
            ),
          ),
          if (_started) _chipsRow(),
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
                        _waiting ? 'Sedang mengetik…' : 'Asisten kebugaran • Online',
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
          tooltip: 'Percakapan baru',
          icon: const Icon(Icons.refresh_rounded),
          onPressed: _started ? _reset : null,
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
                      else if (m.animate)
                        _TypewriterText(text: m.text, style: textStyle)
                      else
                        Text(m.text, style: textStyle),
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

/// Jawaban yang muncul huruf demi huruf. Tata letak sudah final sejak awal
/// (bagian yang belum muncul transparan), jadi balon tidak bergeser. Ketuk untuk melewati.
class _TypewriterText extends StatefulWidget {
  final String text;
  final TextStyle style;
  const _TypewriterText({required this.text, required this.style});

  @override
  State<_TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<_TypewriterText> {
  late final Characters _chars = widget.text.characters;
  late final int _total = _chars.length;
  int _shown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final step = (_total / 200).ceil().clamp(2, 14).toInt();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _shown = math.min(_total, _shown + step));
      if (_shown >= _total) t.cancel();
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
  }

  @override
  Widget build(BuildContext context) {
    final done = _shown >= _total;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: done ? null : _skip,
      child: done
          ? Text(widget.text, style: widget.style)
          : Text.rich(
              TextSpan(
                style: widget.style,
                children: [
                  TextSpan(text: _chars.take(_shown).toString()),
                  TextSpan(
                    text: _chars.skip(_shown).toString(),
                    style: const TextStyle(color: Colors.transparent),
                  ),
                ],
              ),
            ),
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
