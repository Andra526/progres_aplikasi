import '../../core/network/api_client.dart';
import '../../shared/helpers/json_utils.dart';

/// Satu giliran percakapan yang dikirim sebagai konteks.
class ChatTurn {
  final bool fromUser;
  final String text;
  const ChatTurn({required this.fromUser, required this.text});
}

/// Penghubung ke chatbot GymFit AI (POST /chatbot di backend).
/// Kunci API model bahasa hanya ada di server, tidak pernah di aplikasi.
class ChatbotService {
  final ApiClient _api = ApiClient.instance;

  /// Kirim pertanyaan beserta beberapa pesan sebelumnya, kembalikan jawaban.
  Future<String> ask(String message, {List<ChatTurn> history = const []}) async {
    final data = asMap(
      await _api.post(
        '/chatbot',
        body: {
          'message': message,
          'history': [
            for (final h in history)
              {'role': h.fromUser ? 'user' : 'assistant', 'content': h.text},
          ],
        },
      ),
    );
    return asString(data['reply']);
  }
}
