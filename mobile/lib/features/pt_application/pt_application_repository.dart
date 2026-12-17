import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_client.dart';
import '../../shared/helpers/json_utils.dart';

/// Hasil cek status pendaftaran PT.
class PtApplicationStatus {
  final String code;
  final String status; // PENDING | APPROVED | REJECTED
  final String name;
  final String email;
  final String gymName;
  final String specialization;
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String reviewNote;

  const PtApplicationStatus({
    required this.code,
    required this.status,
    required this.name,
    required this.email,
    required this.gymName,
    required this.specialization,
    required this.createdAt,
    required this.reviewedAt,
    required this.reviewNote,
  });

  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';
  bool get isRejected => status == 'REJECTED';

  factory PtApplicationStatus.fromJson(Map<String, dynamic> j) {
    return PtApplicationStatus(
      code: asString(j['code']),
      status: asString(j['status'], 'PENDING'),
      name: asString(j['name']),
      email: asString(j['email']),
      gymName: asString(j['gymName']),
      specialization: asString(j['specialization']),
      createdAt: asDate(j['createdAt']),
      reviewedAt: j['reviewedAt'] == null ? null : asDate(j['reviewedAt']),
      reviewNote: asString(j['reviewNote']),
    );
  }
}

class PtApplicationRepository {
  final ApiClient _api = ApiClient.instance;

  static const _emailKey = 'pt_app_email';
  static const _codeKey = 'pt_app_code';

  /// Kirim pendaftaran + 4 berkas. Mengembalikan kode pendaftaran.
  Future<String> submit({
    required Map<String, String> fields,
    required List<UploadFile> files,
  }) async {
    final data = await _api.postMultipart(
      '/trainer-applications',
      fields: fields,
      files: files,
    );
    final code = asString(asMap(data)['code']);
    await remember(fields['email'] ?? '', code);
    return code;
  }

  Future<PtApplicationStatus> check(String email, String code) async {
    final data = await _api.get(
      '/trainer-applications/status',
      query: {'email': email.trim(), 'code': code.trim()},
    );
    return PtApplicationStatus.fromJson(asMap(data));
  }

  Future<void> remember(String email, String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_emailKey, email.trim());
    await prefs.setString(_codeKey, code.trim());
  }

  /// Email + kode yang tersimpan dari pendaftaran terakhir di perangkat ini.
  Future<({String email, String code})?> saved() async {
    final prefs = await SharedPreferences.getInstance();
    final e = prefs.getString(_emailKey);
    final c = prefs.getString(_codeKey);
    if (e == null || c == null || e.isEmpty || c.isEmpty) return null;
    return (email: e, code: c);
  }

  Future<void> forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_emailKey);
    await prefs.remove(_codeKey);
  }
}
