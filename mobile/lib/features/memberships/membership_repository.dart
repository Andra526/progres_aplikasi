import '../../core/network/api_client.dart';
import '../../shared/helpers/json_utils.dart';
import 'membership.dart';

/// Hasil memulai pembayaran: membership PENDING + alamat halaman bayar Midtrans.
class PaymentStart {
  final String membershipId;
  final String status;
  final String? redirectUrl;

  const PaymentStart({
    required this.membershipId,
    required this.status,
    this.redirectUrl,
  });
}

class MembershipRepository {
  final ApiClient _api = ApiClient.instance;

  /// Membership aktif (masa berlaku terpanjang) atau null.
  Future<Membership?> active() async {
    final data = asMap(await _api.get('/memberships/me/active'));
    final active = data['active'];
    if (active is Map) return Membership.fromJson(asMap(active));
    return null;
  }

  Future<List<Membership>> mine() async {
    final data = await _api.get('/memberships/me');
    return asList(data).map((e) => Membership.fromJson(asMap(e))).toList();
  }

  /// Mulai pembayaran paket lewat Midtrans. Membership baru aktif setelah lunas.
  Future<PaymentStart> startPayment(String planId) async {
    final data = asMap(await _api.post('/memberships', body: {'planId': planId}));
    return PaymentStart(
      membershipId: asString(data['id']),
      status: asString(data['status']),
      redirectUrl: asStringOrNull(data['redirectUrl']),
    );
  }

  /// Status pembayaran: PENDING | ACTIVE | FAILED (| EXPIRED).
  Future<String> paymentStatus(String membershipId) async {
    final data = asMap(await _api.get('/memberships/$membershipId/status'));
    return asString(data['status']);
  }
}
