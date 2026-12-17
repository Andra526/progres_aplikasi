import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/errors/error_message.dart';
import '../../core/network/api_client.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/fx.dart';
import '../gym_selection/gym.dart';
import '../gym_selection/gym_repository.dart';
import 'pt_application_repository.dart';
import 'pt_application_status_screen.dart';

const int _maxBytes = 5 * 1024 * 1024;

String _mimeOf(String filename) {
  final ext = filename.toLowerCase().split('.').last;
  switch (ext) {
    case 'pdf':
      return 'application/pdf';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    default:
      return 'image/jpeg';
  }
}

class _Picked {
  final String name;
  final List<int> bytes;
  const _Picked(this.name, this.bytes);
}

/// Formulir pendaftaran Personal Trainer (data + 4 berkas) -> ditinjau Superadmin.
/// Ditampilkan di dalam halaman Daftar saat memilih "Personal Trainer".
class PtApplicationForm extends StatefulWidget {
  const PtApplicationForm({super.key});

  @override
  State<PtApplicationForm> createState() => _PtApplicationFormState();
}

class _PtApplicationFormState extends State<PtApplicationForm> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _specialization = TextEditingController();
  final _experience = TextEditingController(text: '0');
  final _bio = TextEditingController();
  final _certName = TextEditingController();

  final _repo = PtApplicationRepository();
  final _picker = ImagePicker();

  List<Gym> _gyms = [];
  String? _gymId;
  bool _loadingGyms = true;
  bool _submitting = false;
  bool _hidePassword = true;
  String? _error;

  _Picked? _photo;
  _Picked? _ktp;
  _Picked? _cv;
  _Picked? _certificate;

  @override
  void initState() {
    super.initState();
    _loadGyms();
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _specialization, _experience, _bio, _certName]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadGyms() async {
    try {
      final gyms = await GymRepository().list();
      if (!mounted) return;
      setState(() {
        _gyms = gyms;
        _gymId = gyms.isNotEmpty ? gyms.first.id : null;
        _loadingGyms = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingGyms = false;
        _error = errorMessage(e);
      });
    }
  }

  // ---------------------------------------------------------------- pemilih berkas

  Future<void> _pickImage(void Function(_Picked) assign) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ambil dengan kamera'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final x = await _picker.pickImage(source: source, maxWidth: 1800, imageQuality: 85);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!_checkSize(bytes.length)) return;
      setState(() => assign(_Picked(x.name.isEmpty ? 'foto.jpg' : x.name, bytes)));
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak bisa membuka kamera/galeri.');
    }
  }

  Future<void> _pickDocument(void Function(_Picked) assign) async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
      );
      final f = res?.files.single;
      if (f == null || f.bytes == null) return;
      if (!_checkSize(f.bytes!.length)) return;
      setState(() => assign(_Picked(f.name, f.bytes!)));
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak bisa membuka berkas.');
    }
  }

  bool _checkSize(int bytes) {
    if (bytes > _maxBytes) {
      setState(() => _error = 'Ukuran berkas maksimal 5 MB.');
      return false;
    }
    setState(() => _error = null);
    return true;
  }

  // ---------------------------------------------------------------- kirim

  String? _validate() {
    if (_name.text.trim().length < 2) return 'Isi nama lengkap.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      return 'Isi email aktif yang valid — hasil verifikasi dikirim ke email ini.';
    }
    if (!RegExp(r'^[0-9+\-\s]{8,16}$').hasMatch(_phone.text.trim())) {
      return 'Isi No. HP yang valid (8–16 digit).';
    }
    if (_password.text.length < 6) return 'Password minimal 6 karakter.';
    if (_gymId == null) return 'Pilih cabang gym tujuan.';
    if (_specialization.text.trim().length < 3) return 'Isi spesialisasi (mis. Strength & Conditioning).';
    final exp = int.tryParse(_experience.text.trim());
    if (exp == null || exp < 0 || exp > 60) return 'Pengalaman harus 0–60 tahun.';
    if (_certName.text.trim().length < 2) return 'Isi nama sertifikasi yang Anda unggah.';
    if (_photo == null) return 'Unggah foto diri.';
    if (_ktp == null) return 'Unggah foto KTP.';
    if (_cv == null) return 'Unggah CV.';
    if (_certificate == null) return 'Unggah 1 sertifikat.';
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final email = _email.text.trim().toLowerCase();
      final code = await _repo.submit(
        fields: {
          'name': _name.text.trim(),
          'email': email,
          'phone': _phone.text.trim(),
          'password': _password.text,
          'gymId': _gymId!,
          'specialization': _specialization.text.trim(),
          'experienceYears': _experience.text.trim(),
          'bio': _bio.text.trim(),
          'certificateName': _certName.text.trim(),
        },
        files: [
          UploadFile(field: 'photo', filename: _photo!.name, bytes: _photo!.bytes, contentType: _mimeOf(_photo!.name)),
          UploadFile(field: 'ktp', filename: _ktp!.name, bytes: _ktp!.bytes, contentType: _mimeOf(_ktp!.name)),
          UploadFile(field: 'cv', filename: _cv!.name, bytes: _cv!.bytes, contentType: _mimeOf(_cv!.name)),
          UploadFile(field: 'certificate', filename: _certificate!.name, bytes: _certificate!.bytes, contentType: _mimeOf(_certificate!.name)),
        ],
      );
      if (!mounted) return;
      Navigator.pushReplacementNamed(
        context,
        AppRouter.ptStatus,
        arguments: PtStatusArgs(email: email, code: code, justSubmitted: true),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = errorMessage(e);
      });
    }
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
            FadeSlideIn(child: _hero()),
            const SizedBox(height: 18),
            FadeSlideIn(
              index: 1,
              child: _section(
                icon: Icons.person_rounded,
                title: 'Data diri',
                children: [
                  _field(_name, 'Nama lengkap', Icons.badge_outlined),
                  _field(_email, 'Email aktif', Icons.alternate_email_rounded,
                      type: TextInputType.emailAddress,
                      hint: 'Hasil verifikasi dikirim ke email ini'),
                  _field(_phone, 'No. HP / WhatsApp', Icons.phone_outlined, type: TextInputType.phone),
                  _field(
                    _password,
                    'Password akun (min. 6)',
                    Icons.lock_outline_rounded,
                    obscure: _hidePassword,
                    suffix: IconButton(
                      icon: Icon(_hidePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                      onPressed: () => setState(() => _hidePassword = !_hidePassword),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FadeSlideIn(
              index: 2,
              child: _section(
                icon: Icons.fitness_center_rounded,
                title: 'Profil kepelatihan',
                children: [
                  _gymDropdown(),
                  _field(_specialization, 'Spesialisasi', Icons.bolt_rounded),
                  _field(_experience, 'Pengalaman (tahun)', Icons.timeline_rounded, type: TextInputType.number),
                  _field(_bio, 'Tentang Anda (opsional)', Icons.notes_rounded, lines: 3),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FadeSlideIn(
              index: 3,
              child: _section(
                icon: Icons.folder_copy_rounded,
                title: 'Berkas pendukung',
                subtitle: 'JPG/PNG/PDF, maksimal 5 MB per berkas. Hanya dilihat Superadmin.',
                children: [
                  _fileTile('Foto diri', Icons.account_circle_outlined, _photo, () => _pickImage((p) => _photo = p)),
                  _fileTile('Foto KTP', Icons.credit_card_rounded, _ktp, () => _pickImage((p) => _ktp = p)),
                  _fileTile('CV', Icons.description_outlined, _cv, () => _pickDocument((p) => _cv = p)),
                  _field(_certName, 'Nama sertifikasi (mis. ACE CPT)', Icons.workspace_premium_outlined),
                  _fileTile('Sertifikat (1 berkas)', Icons.verified_outlined, _certificate, () => _pickDocument((p) => _certificate = p)),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE8E8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13))),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            Pressable(
              onTap: _submitting ? null : _submit,
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _submitting ? AppColors.limeSoft : AppColors.lime,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: softShadow(0.1),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black),
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.send_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Kirim pendaftaran', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Setelah dikirim, Superadmin akan meninjau berkas Anda. Anda bisa cek statusnya kapan saja.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
      ],
    );
  }

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: blackCardDecoration(radius: 24),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(99)),
                  child: const Text('GABUNG SEBAGAI PT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Daftar Personal\nTrainer',
                  style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.1),
                ),
                const SizedBox(height: 8),
                Text(
                  'Lengkapi data & berkas. Tim kami memverifikasi sebelum akun aktif.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: AppColors.lime, shape: BoxShape.circle),
            child: const Icon(Icons.fitness_center_rounded, size: 30),
          ),
        ],
      ),
    );
  }

  Widget _section({
    required IconData icon,
    required String title,
    String? subtitle,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: AppColors.limeSoft, borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, size: 19),
              ),
              const SizedBox(width: 10),
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
          const SizedBox(height: 14),
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            children[i],
          ],
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label,
    IconData icon, {
    TextInputType? type,
    bool obscure = false,
    Widget? suffix,
    int lines = 1,
    String? hint,
  }) {
    return TextField(
      controller: c,
      keyboardType: type,
      obscureText: obscure,
      maxLines: obscure ? 1 : lines,
      decoration: InputDecoration(
        labelText: label,
        helperText: hint,
        labelStyle: const TextStyle(color: Colors.grey, fontSize: 14),
        prefixIcon: Icon(icon, color: Colors.grey, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF7F7F4),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.limeDark, width: 1.5),
        ),
      ),
    );
  }

  Widget _gymDropdown() {
    if (_loadingGyms) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Center(child: CircularProgressIndicator(color: Colors.black)),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: const Color(0xFFF7F7F4), borderRadius: BorderRadius.circular(14)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _gymId,
          isExpanded: true,
          hint: const Text('Pilih cabang gym'),
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          items: _gyms
              .map((g) => DropdownMenuItem<String>(
                    value: g.id,
                    child: Text(g.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
                  ))
              .toList(),
          onChanged: (v) => setState(() => _gymId = v),
        ),
      ),
    );
  }

  Widget _fileTile(String label, IconData icon, _Picked? file, VoidCallback onTap) {
    final done = file != null;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: done ? AppColors.limeSoft : const Color(0xFFF7F7F4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: done ? AppColors.limeDark : Colors.transparent),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: done ? AppColors.lime : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(done ? Icons.check_rounded : icon, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(
                    done ? file.name : 'Ketuk untuk memilih',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(done ? Icons.swap_horiz_rounded : Icons.upload_rounded, color: Colors.black54, size: 20),
          ],
        ),
      ),
    );
  }
}
