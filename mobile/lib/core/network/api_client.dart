import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';
import 'api_interceptor.dart';

/// Berkas yang dikirim lewat multipart (dibaca ke memori agar jalan di HP & web).
class UploadFile {
  final String field;
  final String filename;
  final List<int> bytes;
  final String contentType; // mis. image/jpeg, application/pdf
  const UploadFile({
    required this.field,
    required this.filename,
    required this.bytes,
    required this.contentType,
  });
}

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  final http.Client _http = http.Client();
  final ApiInterceptor interceptor = ApiInterceptor(TokenStorage.instance);

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);

  Future<dynamic> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  Future<dynamic> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<dynamic> delete(String path) => _send('DELETE', path);

  /// Kirim form + berkas (multipart/form-data).
  Future<dynamic> postMultipart(
    String path, {
    required Map<String, String> fields,
    required List<UploadFile> files,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final headers = await interceptor.buildHeaders()
      ..remove('Content-Type'); // boundary diatur otomatis oleh MultipartRequest
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(headers)
      ..fields.addAll(fields);
    for (final f in files) {
      request.files.add(
        http.MultipartFile.fromBytes(
          f.field,
          f.bytes,
          filename: f.filename,
          contentType: MediaType.parse(f.contentType),
        ),
      );
    }
    try {
      final streamed =
          await _http.send(request).timeout(const Duration(minutes: 2));
      final response = await http.Response.fromStream(streamed);
      return interceptor.handle(
        response,
        hadToken: headers.containsKey('Authorization'),
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Unggah terlalu lama. Cek koneksi lalu coba lagi.');
    } catch (_) {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Pastikan backend berjalan.',
      );
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path').replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
    final headers = await interceptor.buildHeaders();
    final request = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);

    try {
      final streamed = await _http.send(request).timeout(ApiConfig.timeout);
      final response = await http.Response.fromStream(streamed);
      return interceptor.handle(
        response,
        hadToken: headers.containsKey('Authorization'),
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Server tidak merespons. Coba lagi.');
    } catch (_) {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Pastikan backend berjalan.',
      );
    }
  }
}
