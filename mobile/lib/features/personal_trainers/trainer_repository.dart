import '../../core/network/api_client.dart';
import '../../shared/helpers/json_utils.dart';
import 'trainer.dart';

class TrainerRepository {
  final ApiClient _api = ApiClient.instance;

  Future<List<Trainer>> list({String? gymId}) async {
    final data = await _api.get(
      '/trainers',
      query: gymId == null ? null : {'gymId': gymId},
    );
    return asList(data).map((e) => Trainer.fromJson(asMap(e))).toList();
  }

  /// Data terbaru satu trainer (dipakai agar nomor WhatsApp selalu yang terkini).
  Future<Trainer> getById(String id) async {
    final data = await _api.get('/trainers/$id');
    return Trainer.fromJson(asMap(data));
  }

  Future<Trainer> me() async {
    final data = await _api.get('/trainers/me');
    return Trainer.fromJson(asMap(data));
  }

  Future<PtDashboard> dashboard() async {
    final data = await _api.get('/trainers/me/dashboard');
    return PtDashboard.fromJson(asMap(data));
  }

  /// Ubah profil trainer sendiri (spesialisasi, pengalaman, bio).
  Future<Trainer> updateMe({
    String? specialization,
    int? experienceYears,
    String? bio,
  }) async {
    final data = await _api.patch(
      '/trainers/me',
      body: {
        if (specialization != null) 'specialization': specialization,
        if (experienceYears != null) 'experienceYears': experienceYears,
        if (bio != null) 'bio': bio,
      },
    );
    return Trainer.fromJson(asMap(data));
  }
}
