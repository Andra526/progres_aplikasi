import '../../core/network/api_client.dart';
import '../../shared/helpers/json_utils.dart';

/// Jawaban dari GymFit AI beserta percakapan tempat jawaban itu disimpan.
class ChatReply {
  final String reply;

  /// Terisi saat riwayat tersimpan; dipakai untuk melanjutkan percakapan yang sama.
  final String? conversationId;
  final String title;

  const ChatReply({required this.reply, this.conversationId, this.title = ''});
}

/// Satu baris di daftar riwayat.
class ChatConversation {
  final String id;
  final String title;
  final DateTime updatedAt;
  final bool lastFromUser;
  final String preview;

  const ChatConversation({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.lastFromUser,
    required this.preview,
  });

  factory ChatConversation.fromJson(Map<String, dynamic> json) => ChatConversation(
    id: asString(json['id']),
    title: asString(json['title'], 'Percakapan'),
    updatedAt: asDate(json['updatedAt']),
    lastFromUser: asString(json['lastRole']) == 'user',
    preview: asString(json['preview']),
  );
}

/// Pesan tersimpan di dalam satu percakapan.
class ChatStoredMessage {
  final String id;
  final bool fromUser;
  final String text;
  final DateTime time;

  const ChatStoredMessage({
    required this.id,
    required this.fromUser,
    required this.text,
    required this.time,
  });

  factory ChatStoredMessage.fromJson(Map<String, dynamic> json) => ChatStoredMessage(
    id: asString(json['id']),
    fromUser: asString(json['role']) == 'user',
    text: asString(json['content']),
    time: asDate(json['createdAt']),
  );
}

class ChatConversationDetail {
  final String id;
  final String title;
  final List<ChatStoredMessage> messages;

  const ChatConversationDetail({
    required this.id,
    required this.title,
    required this.messages,
  });
}

/// Penghubung ke chatbot GymFit AI dan riwayat percakapannya (backend /chatbot).
/// Kunci API model bahasa hanya ada di server, tidak pernah di aplikasi.
class ChatbotService {
  final ApiClient _api = ApiClient.instance;

  /// Kirim pertanyaan. Isi [conversationId] untuk melanjutkan percakapan; konteksnya
  /// dibaca server dari riwayat. Kosong = percakapan baru.
  Future<ChatReply> ask(String message, {String? conversationId}) async {
    final data = asMap(
      await _api.post(
        '/chatbot',
        body: {
          'message': message,
          if (conversationId != null) 'conversationId': conversationId,
        },
      ),
    );
    return ChatReply(
      reply: asString(data['reply']),
      conversationId: asStringOrNull(data['conversationId']),
      title: asString(data['title']),
    );
  }

  /// Daftar percakapan (terbaru dulu).
  Future<List<ChatConversation>> conversations() async {
    final data = await _api.get('/chatbot/conversations');
    return asList(data).map((e) => ChatConversation.fromJson(asMap(e))).toList();
  }

  Future<ChatConversationDetail> conversation(String id) async {
    final data = asMap(await _api.get('/chatbot/conversations/$id'));
    return ChatConversationDetail(
      id: asString(data['id']),
      title: asString(data['title']),
      messages: asList(data['messages']).map((e) => ChatStoredMessage.fromJson(asMap(e))).toList(),
    );
  }

  Future<void> deleteConversation(String id) => _api.delete('/chatbot/conversations/$id');

  Future<void> clearConversations() => _api.delete('/chatbot/conversations');
}
