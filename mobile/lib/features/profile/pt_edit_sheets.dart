import 'package:flutter/material.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../personal_trainers/trainer_repository.dart';

/// Pilihan cepat spesialisasi. PT tetap bisa menulis sendiri.
const kSpecializations = [
  'Hypertrophy & Bodybuilding',
  'Strength & Powerlifting',
  'Weight Loss & Fat Burn',
  'Functional Training',
  'Calisthenics',
  'Yoga & Mobility',
  'Boxing & Cardio',
  'Rehabilitasi & Pemulihan Cedera',
  'Nutrisi & Diet Coaching',
];

Future<bool> _open(BuildContext context, Widget sheet) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => sheet,
  );
  return r == true;
}

Future<bool> showSpecializationSheet(BuildContext context, String current) =>
    _open(context, _SpecializationSheet(current: current));

Future<bool> showExperienceSheet(BuildContext context, int current) =>
    _open(context, _ExperienceSheet(current: current));

Future<bool> showBioSheet(BuildContext context, String current) =>
    _open(context, _BioSheet(current: current));

/// Kerangka sheet: judul, isi, tombol Simpan (dengan loading & pesan error).
class _SheetFrame extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Widget body;
  final Future<void> Function() onSave;
  const _SheetFrame({
    required this.title,
    required this.body,
    required this.onSave,
    this.subtitle,
  });

  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame> {
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is String ? e : errorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(widget.title,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            if (widget.subtitle != null) ...[
              const SizedBox(height: 4),
              Text(widget.subtitle!,
                  style: const TextStyle(color: Colors.grey, fontSize: 13)),
            ],
            const SizedBox(height: 16),
            widget.body,
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Simpan',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

InputDecoration _fieldDecoration(String hint) => InputDecoration(
  hintText: hint,
  filled: true,
  fillColor: const Color(0xFFF3F3F3),
  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Colors.black, width: 1.4),
  ),
);

// ------------------------------------------------------------ spesialisasi

class _SpecializationSheet extends StatefulWidget {
  final String current;
  const _SpecializationSheet({required this.current});

  @override
  State<_SpecializationSheet> createState() => _SpecializationSheetState();
}

class _SpecializationSheetState extends State<_SpecializationSheet> {
  late final _text = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = _text.text.trim();
    if (v.length < 3) throw 'Spesialisasi minimal 3 karakter.';
    await TrainerRepository().updateMe(specialization: v);
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Ubah Spesialisasi',
      subtitle: 'Pilih salah satu atau tulis sendiri. Tampil di profil Anda untuk member.',
      onSave: _save,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in kSpecializations)
                GestureDetector(
                  onTap: () => setState(() => _text.text = s),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: _text.text.trim() == s ? AppColors.lime : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _text.text.trim() == s
                            ? AppColors.lime
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Text(
                      s,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: _text.text.trim() == s
                            ? FontWeight.bold
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Atau tulis sendiri',
              style: TextStyle(fontSize: 12.5, color: Colors.grey)),
          const SizedBox(height: 6),
          TextField(
            controller: _text,
            maxLength: 60,
            onChanged: (_) => setState(() {}),
            decoration: _fieldDecoration('Contoh: Muay Thai & Conditioning'),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- pengalaman

class _ExperienceSheet extends StatefulWidget {
  final int current;
  const _ExperienceSheet({required this.current});

  @override
  State<_ExperienceSheet> createState() => _ExperienceSheetState();
}

class _ExperienceSheetState extends State<_ExperienceSheet> {
  late int _years = widget.current;

  Widget _round(IconData icon, VoidCallback? onTap) => InkWell(
    onTap: onTap,
    customBorder: const CircleBorder(),
    child: Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: onTap == null ? Colors.grey.shade200 : AppColors.lime,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: Colors.black),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Pengalaman Melatih',
      subtitle: 'Berapa tahun Anda sudah menjadi Personal Trainer?',
      onSave: () => TrainerRepository().updateMe(experienceYears: _years),
      body: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _round(Icons.remove, _years > 0 ? () => setState(() => _years--) : null),
          const SizedBox(width: 28),
          Column(
            children: [
              Text('$_years',
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
              const Text('tahun', style: TextStyle(color: Colors.grey)),
            ],
          ),
          const SizedBox(width: 28),
          _round(Icons.add, _years < 60 ? () => setState(() => _years++) : null),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------- bio

class _BioSheet extends StatefulWidget {
  final String current;
  const _BioSheet({required this.current});

  @override
  State<_BioSheet> createState() => _BioSheetState();
}

class _BioSheetState extends State<_BioSheet> {
  late final _text = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Tentang Saya',
      subtitle: 'Perkenalan singkat yang dilihat member saat memilih PT.',
      onSave: () => TrainerRepository().updateMe(bio: _text.text.trim()),
      body: TextField(
        controller: _text,
        minLines: 4,
        maxLines: 6,
        maxLength: 300,
        decoration: _fieldDecoration('Ceritakan pengalaman dan gaya melatih Anda'),
      ),
    );
  }
}
