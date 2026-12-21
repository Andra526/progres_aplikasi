import '../../core/network/api_client.dart';
import '../../shared/helpers/json_utils.dart';
import '../../shared/models/user_model.dart';
import '../authentication/session_controller.dart';

class ProfileRepository {
  final ApiClient _api = ApiClient.instance;

  /// Ubah nama / nomor HP, lalu perbarui sesi agar seluruh layar ikut berubah.
  Future<AppUser> updateMe({String? name, String? phone}) async {
    final data = await _api.patch(
      '/users/me',
      body: {
        if (name != null) 'name': name,
        if (phone != null) 'phone': phone,
      },
    );
    final updated = AppUser.fromJson(Map<String, dynamic>.from(data as Map));
    final current = session.user;
    session.setUser(
      current == null
          ? updated
          : current.copyWith(name: updated.name, phone: updated.phone),
    );
    return updated;
  }

  /// Tambah / ganti foto profil.
  Future<AppUser> uploadPhoto({
    required List<int> bytes,
    required String filename,
    required String contentType,
  }) async {
    final data = await _api.postMultipart(
      '/users/me/photo',
      fields: const {},
      files: [
        UploadFile(field: 'photo', filename: filename, bytes: bytes, contentType: contentType),
      ],
    );
    return _apply(data);
  }

  Future<AppUser> deletePhoto() async => _apply(await _api.delete('/users/me/photo'));

  AppUser _apply(dynamic data) {
    final user = AppUser.fromJson(asMap(data));
    session.setUser(user);
    return user;
  }
}
