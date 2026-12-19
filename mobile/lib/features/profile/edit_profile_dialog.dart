import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/errors/error_message.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/fx.dart';
import '../../shared/widgets/sakuga.dart';
import '../authentication/session_controller.dart';
import 'profile_repository.dart';

/// Dialog ubah nama dan nomor HP. Mengembalikan true jika berhasil disimpan.
/// [isTrainer]: nomor wajib diisi karena dipakai member untuk chat via WhatsApp.
Future<bool> showEditProfileDialog(
  BuildContext context, {
  bool isTrainer = false,
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (context, _, __) => _EditProfileCard(isTrainer: isTrainer),
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeIn,
      );
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 0.86, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
  return result ?? false;
}

class _EditProfileCard extends StatefulWidget {
  final bool isTrainer;
  const _EditProfileCard({required this.isTrainer});

  @override
  State<_EditProfileCard> createState() => _EditProfileCardState();
}

class _EditProfileCardState extends State<_EditProfileCard>
    with TickerProviderStateMixin {
  late final _name = TextEditingController(text: session.user?.name ?? '');
  late final _phone = TextEditingController(text: session.user?.phone ?? '');
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _shake.dispose();
    _intro.dispose();
    super.dispose();
  }

  void _fail(String message) {
    setState(() {
      _error = message;
      _saving = false;
    });
    _shake.forward(from: 0);
  }

  Future<void> _save() async {
    final newName = _name.text.trim();
    if (newName.length < 2) return _fail('Nama minimal 2 karakter.');
    final newPhone = _phone.text.trim();
    if (widget.isTrainer && newPhone.isEmpty)
      return _fail('Nomor WhatsApp wajib diisi.');
    if (newPhone.isNotEmpty &&
        !RegExp(r'^[0-9+\-\s]{8,16}$').hasMatch(newPhone)) {
      return _fail('No. HP tidak valid (8-16 digit).');
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ProfileRepository().updateMe(
        name: newName,
        phone: newPhone.isEmpty ? null : newPhone,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _fail(errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AnimatedBuilder(
                animation: _shake,
                builder: (context, child) {
                  final t = _shake.value;
                  final dx = math.sin(t * math.pi * 7) * (1 - t) * 12;
                  return Transform.translate(
                    offset: Offset(dx, 0),
                    child: child,
                  );
                },
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: softShadow(0.2),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [_header(), _body()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final initial = (session.user?.name ?? '?').trim();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0E0E0E), Color(0xFF2A2A2A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -50,
            top: -50,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.lime.withValues(alpha: 0.18),
              ),
            ),
          ),
          Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: SpeedLinesPainter(
                          _intro,
                          AppColors.lime,
                          radius: 70,
                        ),
                      ),
                    ),
                    ScaleTransition(
                      scale: CurvedAnimation(
                        parent: _intro,
                        curve: Curves.elasticOut,
                      ),
                      child: Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          initial.isEmpty ? '?' : initial[0].toUpperCase(),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ubah Data Pribadi',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Perbarui nama dan nomor HP',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SakugaEntrance(
            child: TextField(
              controller: _name,
              cursorColor: Colors.black,
              style: const TextStyle(fontWeight: FontWeight.w600),
              decoration: squareDecoration(
                'Nama lengkap',
                Icons.person_outline_rounded,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SakugaEntrance(
            index: 1,
            child: TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              cursorColor: Colors.black,
              style: const TextStyle(fontWeight: FontWeight.w600),
              decoration: squareDecoration(
                widget.isTrainer ? 'No. WhatsApp' : 'No. HP',
                Icons.phone_outlined,
                helper: widget.isTrainer
                    ? 'Dipakai member saat menekan "Chat via WhatsApp"'
                    : null,
              ),
            ),
          ),
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFDE8E8),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Colors.redAccent,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Pressable(
                  onTap: _saving ? null : () => Navigator.pop(context, false),
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFFDDDDD6),
                        width: 1.6,
                      ),
                    ),
                    child: const Text(
                      'Batal',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: ShineButton(
                  label: 'Simpan',
                  icon: Icons.check_rounded,
                  height: 52,
                  loading: _saving,
                  onTap: _saving ? null : _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
