import 'package:flutter/material.dart';

import '../../core/errors/error_message.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/fx.dart';
import 'pt_application_repository.dart';

class PtStatusArgs {
  final String email;
  final String code;
  final bool justSubmitted;
  const PtStatusArgs({required this.email, required this.code, this.justSubmitted = false});
}

/// "Status Pendaftaran PT": badge, penjelasan, dan tahapan pendaftaran.
class PtApplicationStatusScreen extends StatefulWidget {
  final PtStatusArgs? initial;
  const PtApplicationStatusScreen({super.key, this.initial});

  @override
  State<PtApplicationStatusScreen> createState() => _PtApplicationStatusScreenState();
}

class _PtApplicationStatusScreenState extends State<PtApplicationStatusScreen> {
  final _repo = PtApplicationRepository();
  final _email = TextEditingController();
  final _code = TextEditingController();

  PtApplicationStatus? _status;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final args = widget.initial;
    if (args != null) {
      _email.text = args.email;
      _code.text = args.code;
      await _check();
      return;
    }
    final saved = await _repo.saved();
    if (saved != null) {
      _email.text = saved.email;
      _code.text = saved.code;
      await _check();
    } else if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _check() async {
    if (_email.text.trim().isEmpty || _code.text.trim().isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Isi email dan kode pendaftaran.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await _repo.check(_email.text, _code.text);
      await _repo.remember(s.email, s.code);
      if (!mounted) return;
      setState(() {
        _status = s;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = null;
        _loading = false;
        _error = errorMessage(e);
      });
    }
  }

  Future<void> _lookupAnother() async {
    await _repo.forget();
    if (!mounted) return;
    setState(() {
      _status = null;
      _email.clear();
      _code.clear();
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 4),
                const Text('Status Pendaftaran PT', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator(color: Colors.black)),
              )
            else if (_status == null)
              FadeSlideIn(child: _lookupForm())
            else
              ..._statusView(_status!),
          ],
        ),
      ),
    );
  }

  Widget _lookupForm() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Cek status pendaftaran', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text(
            'Masukkan email dan kode pendaftaran (format PT-XXXXXX) yang dikirim ke email Anda.',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: _dec('Email', Icons.alternate_email_rounded),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: _dec('Kode pendaftaran', Icons.confirmation_number_outlined),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
          ],
          const SizedBox(height: 18),
          Pressable(
            onTap: _check,
            child: Container(
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(14)),
              child: const Text('Cek status', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pushReplacementNamed(context, AppRouter.ptApply),
              child: const Text('Belum mendaftar? Daftar sebagai PT', style: TextStyle(color: Colors.black)),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _dec(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.grey, size: 20),
        filled: true,
        fillColor: const Color(0xFFF7F7F4),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.limeDark, width: 1.5),
        ),
      );

  List<Widget> _statusView(PtApplicationStatus s) {
    final Color tone = s.isApproved ? const Color(0xFF1F8A4C) : s.isRejected ? Colors.redAccent : const Color(0xFFF59E0B);
    final Color toneSoft = s.isApproved ? const Color(0xFFDFF5E7) : s.isRejected ? const Color(0xFFFDE2E2) : const Color(0xFFFDF0D2);
    final String badge = s.isApproved ? 'Diterima' : s.isRejected ? 'Ditolak' : 'Pending';
    final IconData icon = s.isApproved ? Icons.verified_rounded : s.isRejected ? Icons.cancel_rounded : Icons.schedule_rounded;
    final String title = s.isApproved ? 'Pendaftaran Disetujui' : s.isRejected ? 'Pendaftaran Belum Disetujui' : 'Pendaftaran Sedang Ditinjau';
    final String desc = s.isApproved
        ? 'Selamat, ${s.name}! Akun Personal Trainer Anda sudah aktif. Silakan login memakai email dan password yang Anda buat.'
        : s.isRejected
            ? 'Mohon maaf, data atau berkas Anda belum dapat kami setujui. Perbaiki lalu daftar ulang.'
            : 'Tim kami sedang memeriksa data dan berkas Anda. Proses ini biasanya memakan waktu 1–2 hari kerja.';

    return [
      FadeSlideIn(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: softShadow()),
          child: Column(
            children: [
              Row(
                children: [
                  const Text('Status Pendaftaran PT', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(color: toneSoft, borderRadius: BorderRadius.circular(99)),
                    child: Text(badge, style: TextStyle(color: tone, fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(color: toneSoft, shape: BoxShape.circle),
                child: Icon(icon, color: tone, size: 44),
              ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(desc, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 13.5, height: 1.4)),
              if (s.isRejected && s.reviewNote.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFFDF2F2), borderRadius: BorderRadius.circular(12)),
                  child: Text('Alasan: ${s.reviewNote}', style: const TextStyle(fontSize: 13)),
                ),
              ],
              const SizedBox(height: 14),
              Text('Kode pendaftaran  ${s.code}',
                  style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5, fontSize: 13)),
              Text('${s.gymName} · ${s.specialization}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      FadeSlideIn(
        index: 1,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: softShadow()),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tahapan pendaftaran', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 16),
              _step(1, 'Registrasi berhasil', 'Data dan berkas telah diterima', _StepState.done, last: false),
              _step(
                2,
                s.isPending ? 'Menunggu verifikasi' : 'Verifikasi selesai',
                s.isPending ? 'Superadmin sedang memeriksa berkas' : 'Berkas telah ditinjau Superadmin',
                s.isPending ? _StepState.current : _StepState.done,
                last: false,
              ),
              _step(
                3,
                s.isRejected ? 'Pendaftaran ditolak' : 'Akun aktif',
                s.isApproved ? 'Anda bisa login sebagai PT' : s.isRejected ? 'Silakan daftar ulang' : 'Anda bisa login setelah disetujui',
                s.isApproved ? _StepState.done : s.isRejected ? _StepState.failed : _StepState.todo,
                last: true,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      if (s.isApproved)
        _primary('Login sekarang', Icons.login_rounded, () => Navigator.pushNamedAndRemoveUntil(context, AppRouter.login, (r) => false))
      else if (s.isRejected)
        _primary('Daftar ulang', Icons.refresh_rounded, () => Navigator.pushReplacementNamed(context, AppRouter.ptApply))
      else
        _primary('Perbarui status', Icons.refresh_rounded, _check),
      const SizedBox(height: 8),
      Center(
        child: TextButton(
          onPressed: _lookupAnother,
          child: const Text('Cek pendaftaran lain', style: TextStyle(color: Colors.black54)),
        ),
      ),
    ];
  }

  Widget _primary(String label, IconData icon, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(16), boxShadow: softShadow(0.1)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _step(int n, String title, String sub, _StepState st, {required bool last}) {
    final Color color = switch (st) {
      _StepState.done => const Color(0xFF1F8A4C),
      _StepState.current => const Color(0xFFF59E0B),
      _StepState.failed => Colors.redAccent,
      _StepState.todo => const Color(0xFFD8D6CF),
    };
    final Widget inner = switch (st) {
      _StepState.done => const Icon(Icons.check_rounded, color: Colors.white, size: 18),
      _StepState.failed => const Icon(Icons.close_rounded, color: Colors.white, size: 18),
      _ => Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  child: inner,
                ),
                if (!last) Expanded(child: Container(width: 2, color: const Color(0xFFE7E5E0))),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: st == _StepState.todo ? Colors.grey : Colors.black)),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(color: Colors.grey, fontSize: 12.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _StepState { done, current, failed, todo }
