import '../../core/network/api_client.dart';
import '../../shared/helpers/json_utils.dart';
import 'gym.dart';

class GymRepository {
  final ApiClient _api = ApiClient.instance;

  // Daftar cabang jarang berubah dan dipakai beberapa layar (Beranda, tab Cabang,
  // pemilih cabang). Disimpan sebentar di memori supaya layar terbuka seketika.
  static List<Gym>? _cache;
  static DateTime? _cachedAt;
  static Future<List<Gym>>? _inflight;
  static const Duration _ttl = Duration(minutes: 2);

  /// Hapus cache (mis. saat tarik-untuk-segarkan atau setelah admin mengubah cabang).
  static void invalidate() {
    _cache = null;
    _cachedAt = null;
  }

  Future<List<Gym>> list({bool force = false}) {
    final cached = _cache;
    final at = _cachedAt;
    if (!force && cached != null && at != null && DateTime.now().difference(at) < _ttl) {
      return Future.value(cached);
    }
    // Permintaan yang sedang berjalan dipakai bersama (tidak menembak API dua kali).
    return _inflight ??= _fetch().whenComplete(() => _inflight = null);
  }

  Future<List<Gym>> _fetch() async {
    final data = await _api.get('/gyms');
    final gyms = asList(data).map((e) => Gym.fromJson(asMap(e))).toList();
    _cache = gyms;
    _cachedAt = DateTime.now();
    return gyms;
  }

  Future<Gym> get(String id) async {
    final data = await _api.get('/gyms/$id');
    return Gym.fromJson(asMap(data));
  }

  /// Khusus Admin Gym: ubah info cabang yang dikelola.
  Future<Gym> update(
    String id, {
    String? address,
    String? openHours,
    String? phone,
  }) async {
    final data = await _api.patch(
      '/gyms/$id',
      body: {
        if (address != null) 'address': address,
        if (openHours != null) 'openHours': openHours,
        if (phone != null) 'phone': phone,
      },
    );
    invalidate();
    return Gym.fromJson(asMap(data));
  }
}
