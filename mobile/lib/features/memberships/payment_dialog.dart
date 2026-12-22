import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errors/error_message.dart';
import '../../core/utils/formatters.dart';
import '../gym_selection/gym.dart';
import 'membership_repository.dart';

/// Dialog pembayaran membership lewat Midtrans (Snap).
/// Alur: konfirmasi -> buka halaman bayar Midtrans -> tunggu lunas (cek otomatis).
/// Mengembalikan true jika membership sudah aktif.
Future<bool> showPaymentDialog(
  BuildContext context, {
  required GymPlan plan,
  required String gymName,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PaymentDialog(plan: plan, gymName: gymName),
  );
  return result ?? false;
}

class _PaymentDialog extends StatefulWidget {
  final GymPlan plan;
  final String gymName;
  const _PaymentDialog({required this.plan, required this.gymName});

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog>
    with WidgetsBindingObserver {
  final _repo = MembershipRepository();
  Timer? _timer;
  bool _starting = false;
  bool _checking = false;
  String? _membershipId;
  String? _payUrl;
  String? _error;

  bool get _waiting => _membershipId != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// Kembali ke app setelah bayar di browser -> langsung cek status.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waiting) _check();
  }

  Future<void> _pay() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final start = await _repo.startPayment(widget.plan.id);
      if (!mounted) return;
      // Mode simulasi (server tanpa kunci Midtrans, hanya dev): langsung aktif.
      if (start.status == 'ACTIVE') {
        Navigator.pop(context, true);
        return;
      }
      setState(() {
        _starting = false;
        _membershipId = start.membershipId;
        _payUrl = start.redirectUrl;
      });
      await _openPayPage();
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 3), (_) => _check());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = errorMessage(e);
      });
    }
  }

  Future<void> _openPayPage() async {
    final url = _payUrl;
    if (url == null) return;
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened && mounted) {
      setState(() => _error = 'Halaman pembayaran belum terbuka. Tekan "Buka halaman bayar".');
    }
  }

  Future<void> _check({bool manual = false}) async {
    final id = _membershipId;
    if (id == null || _checking) return;
    _checking = true;
    if (manual && mounted) setState(() {});
    try {
      final status = await _repo.paymentStatus(id);
      if (!mounted) return;
      if (status == 'ACTIVE') {
        _timer?.cancel();
        Navigator.pop(context, true);
      } else if (status == 'FAILED') {
        _timer?.cancel();
        setState(() {
          _membershipId = null;
          _payUrl = null;
          _error = 'Pembayaran gagal atau kedaluwarsa. Silakan coba lagi.';
        });
      } else if (manual) {
        setState(() => _error = 'Pembayaran belum kami terima. Selesaikan dulu di halaman bayar.');
      }
    } catch (_) {
      // Gangguan jaringan sesaat: coba lagi di putaran berikutnya.
    } finally {
      _checking = false;
      if (mounted && manual) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        _waiting
            ? 'Menunggu Pembayaran'
            : 'Konfirmasi Pembayaran ${widget.plan.name}',
      ),
      content: _waiting ? _waitingBody() : _confirmBody(),
      actions: _waiting ? _waitingActions() : _confirmActions(),
    );
  }

  Widget _confirmBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Paket: Membership ${widget.plan.name}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          widget.gymName,
          style: const TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Text(
          'Total Tagihan: ${formatRupiah(widget.plan.price)}',
          style: const TextStyle(
            fontSize: 16,
            color: Colors.black87,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Metode Pembayaran:',
          style: TextStyle(color: Colors.grey, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            children: [
              Icon(Icons.account_balance_wallet, color: Colors.blue),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'QRIS, Virtual Account, atau e-wallet. Pilih di halaman pembayaran berikutnya.',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
        ],
      ],
    );
  }

  Widget _waitingBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Total: ${formatRupiah(widget.plan.price)}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Selesaikan pembayaran di halaman yang terbuka. Status diperbarui otomatis.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Jika sudah membayar, membership akan aktif otomatis meski dialog ini ditutup.',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: _openPayPage,
          child: const Text('Buka halaman bayar'),
        ),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
      ],
    );
  }

  List<Widget> _confirmActions() {
    return [
      TextButton(
        onPressed: _starting ? null : () => Navigator.pop(context, false),
        child: const Text('Batal', style: TextStyle(color: Colors.grey)),
      ),
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
        ),
        onPressed: _starting ? null : _pay,
        child: _starting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Text('Bayar Sekarang'),
      ),
    ];
  }

  List<Widget> _waitingActions() {
    return [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Tutup', style: TextStyle(color: Colors.grey)),
      ),
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
        ),
        onPressed: _checking ? null : () => _check(manual: true),
        child: const Text('Saya sudah bayar'),
      ),
    ];
  }
}
