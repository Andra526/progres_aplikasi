import 'package:flutter/material.dart';

import '../../core/errors/error_message.dart';
import '../../core/utils/formatters.dart';
import '../authentication/session_controller.dart';
import 'chatbot_service.dart';

class _Msg {
  final String text;
  final bool fromUser;
  final DateTime time;
  _Msg(this.text, {required this.fromUser}) : time = DateTime.now();
}

/// Halaman chat dengan asisten kebugaran GymFit AI (jawaban dari server).
class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  static const _suggestions = [
    'Berapa kalori saya hari ini?',
    'Saran makanan tinggi protein',
    'Program latihan untuk pemula',
    'Tips pemulihan setelah latihan',
  ];

  final _service = ChatbotService();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _messages = [];
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    final name = firstName(session.user?.name ?? '');
    _messages.add(_Msg(
      'Halo${name.isEmpty ? '' : ' $name'}! 👋 Saya GymFit AI. Tanyakan apa saja '
      'seputar latihan, pola makan, kalori, atau pemulihan.',
      fromUser: false,
    ));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _waiting) return;
    // Riwayat dikirim sebagai konteks (tanpa sapaan awal, maksimal 8 pesan terakhir).
    final history = [
      for (final m in _messages.skip(1))
        ChatTurn(fromUser: m.fromUser, text: m.text),
    ];
    final recent = history.length > 8 ? history.sublist(history.length - 8) : history;
    setState(() {
      _messages.add(_Msg(text, fromUser: true));
      _input.clear();
      _waiting = true;
    });
    _toBottom();
    String reply;
    try {
      reply = await _service.ask(text, history: recent);
    } catch (e) {
      reply = errorMessage(e);
    }
    if (!mounted) return;
    setState(() {
      _messages.add(_Msg(reply, fromUser: false));
      _waiting = false;
    });
    _toBottom();
  }

  String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.black,
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFFF3E5F5),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome, color: Color(0xFF9C27B0), size: 22),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('GymFit AI',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text('Asisten kebugaran • Online',
                    style: TextStyle(fontSize: 12, color: Color(0xFF22A34A))),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
              itemCount: _messages.length + (_waiting ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == _messages.length) return _typing();
                return _bubble(_messages[i]);
              },
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _suggestions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ActionChip(
                label: Text(_suggestions[i], style: const TextStyle(fontSize: 13)),
                backgroundColor: Colors.white,
                side: BorderSide(color: Colors.grey.shade300),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                onPressed: () => _send(_suggestions[i]),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Tanya seputar latihan & nutrisi...',
                        hintStyle: TextStyle(color: Colors.grey.shade600),
                        filled: true,
                        fillColor: const Color(0xFFF1F1F1),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: _send,
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Colors.black,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.send_rounded, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(_Msg m) {
    final user = m.fromUser;
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        decoration: BoxDecoration(
          color: user ? Colors.black : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: user ? null : Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(m.text,
                  style: TextStyle(
                      fontSize: 16,
                      height: 1.4,
                      color: user ? Colors.white : Colors.black87)),
            ),
            const SizedBox(height: 6),
            Text(_hm(m.time),
                style: TextStyle(
                    fontSize: 12, color: user ? Colors.white60 : Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _typing() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: const Text('GymFit AI sedang mengetik...',
            style: TextStyle(color: Colors.grey, fontSize: 14)),
      ),
    );
  }
}
