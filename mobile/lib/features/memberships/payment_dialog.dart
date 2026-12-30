import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/mascot.dart';
import '../activity/activity.dart';
import '../gym_selection/gym.dart';
import 'membership_repository.dart';

/// Dialog pembayaran membership lewat Midtrans (Snap).
/// Alur: konfirmasi -> buka halaman bayar Midtrans -> tunggu lunas (cek otomatis).
/// Mengembalikan true jika membership sudah aktif.
Future<bool> showPaymentDialog(
  BuildContext context, {
  required GymPlan plan,
  required String gymName,
  PaymentResume? resume,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PaymentDialog(plan: plan, gymName: gymName, resume: resume),
  );
  return result ?? false;
}

/// Tagihan yang sudah ada (status PENDING) yang dilanjutkan dari riwayat.
class PaymentResume {
  final String membershipId;
  final String? redirectUrl;
  const PaymentResume({required this.membershipId, this.redirectUrl});
}

/// Lanjutkan pembayaran dari item riwayat: cek status, lalu buka halaman bayar lagi.
Future<bool> showResumePaymentDialog(BuildContext context, PaymentInfo info) {
  return showPaymentDialog(
    context,
    plan: info.toPlan(),
    gymName: info.gymName,
    resume: PaymentResume(
      membershipId: info.membershipId,
      redirectUrl: info.redirectUrl,
    ),
  );
}

class _PaymentDialog extends StatefulWidget {
  final GymPlan plan;
  final String gymName;
  final PaymentResume? resume;
  const _PaymentDialog({
    required this.plan,
    required this.gymName,
    this.resume,
  });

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
    final resume = widget.resume;
    if (resume != null) {
      // Lanjutkan tagihan lama: langsung masuk ke tampilan menunggu.
      _membershipId = resume.membershipId;
      _payUrl = resume.redirectUrl;
      WidgetsBinding.instance.addPostFrameCallback((_) => _startResume());
    }
  }

  /// Cek dulu (bisa jadi sudah dibayar/kedaluwarsa), baru buka halaman bayar.
  Future<void> _startResume() async {
    await _check();
    if (!mounted || !_waiting) return;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _check());
    await _openPayPage();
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

  IconData get _planIcon {
    final n = widget.plan.name.toLowerCase();
    if (n.contains('hari')) return Icons.calendar_today;
    if (n.contains('tahun')) return Icons.workspace_premium;
    return Icons.calendar_month;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _waiting ? _waitingView() : _confirmView(),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- konfirmasi

  Widget _confirmView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Konfirmasi Pembayaran',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        _summaryCard(),
        const SizedBox(height: 20),
        const Text(
          'Metode pembayaran',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _methodChip(Icons.qr_code_2, 'QRIS'),
            _methodChip(Icons.account_balance_outlined, 'Virtual Account'),
            _methodChip(Icons.account_balance_wallet_outlined, 'E-wallet'),
          ],
        ),
        const SizedBox(height: 10),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline, size: 14, color: Colors.grey),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Pilih metode di halaman pembayaran aman Midtrans.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          _errorBox(_error!),
        ],
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: _outlineStyle(),
                onPressed: _starting ? null : () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                style: _blackStyle(),
                onPressed: _starting ? null : _pay,
                child: _starting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_outline, size: 18),
                            const SizedBox(width: 8),
                            Text('Bayar ${formatRupiah(widget.plan.price)}'),
                          ],
                        ),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Kartu hitam ringkasan paket, senada dengan kartu status membership di beranda.
  Widget _summaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: blackCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_planIcon, color: Colors.black),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Membership ${widget.plan.name}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 13, color: Colors.white54),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            widget.gymName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Total tagihan',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(widget.plan.price),
              style: const TextStyle(
                color: AppColors.lime,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.schedule, size: 14, color: Colors.white70),
                const SizedBox(width: 6),
                Text(
                  'Berlaku ${widget.plan.durationDays} hari',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _methodChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.limeSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.black87),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------- menunggu

  Widget _waitingView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 2),
        // Sambil menunggu, maskot minum dulu.
        const Mascot(pose: MascotPose.minum, height: 104, bob: true),
        const SizedBox(height: 10),
        SizedBox(
          width: 84,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: const LinearProgressIndicator(
              minHeight: 4,
              color: AppColors.lime,
              backgroundColor: AppColors.limeSoft,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Menunggu Pembayaran',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Selesaikan pembayaran di halaman yang terbuka. Status diperbarui otomatis.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey, fontSize: 13),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: blackCardDecoration(radius: 16),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(_planIcon, size: 18, color: Colors.black),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Membership ${widget.plan.name}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatRupiah(widget.plan.price),
                style: const TextStyle(
                  color: AppColors.lime,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F4F4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.black54),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Jika sudah membayar, membership aktif otomatis meski dialog ini ditutup.',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: _openPayPage,
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const Text('Buka halaman bayar'),
          style: TextButton.styleFrom(foregroundColor: Colors.black87),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          _errorBox(_error!),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: _outlineStyle(),
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Tutup'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                style: _blackStyle(),
                onPressed: _checking ? null : () => _check(manual: true),
                child: _checking
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Saya sudah bayar'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------------------------- bantu

  Widget _errorBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEDED),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 16, color: Colors.redAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  ButtonStyle _blackStyle() => ElevatedButton.styleFrom(
    backgroundColor: Colors.black,
    foregroundColor: Colors.white,
    minimumSize: const Size.fromHeight(50),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
  );

  ButtonStyle _outlineStyle() => OutlinedButton.styleFrom(
    foregroundColor: Colors.black87,
    minimumSize: const Size.fromHeight(50),
    side: BorderSide(color: Colors.grey.shade300),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
  );
}
