/// Penghubung ke chatbot. Saat ini HANYA tampilan: balasan masih contoh.
///
/// Untuk menyambungkan ke NLP/backend nanti, cukup ganti isi [ask]
/// (mis. POST ke endpoint chatbot dan kembalikan teks jawabannya).
/// Layar tidak perlu diubah.
class ChatbotService {
  Future<String> ask(String message) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    return 'Fitur chatbot belum terhubung ke server. '
        'Nanti pertanyaan "$message" akan dijawab di sini.';
  }
}
