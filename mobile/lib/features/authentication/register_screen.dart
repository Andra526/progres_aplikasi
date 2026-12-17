import 'package:flutter/material.dart';

import '../../core/errors/error_message.dart';
import '../../core/router/app_router.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';
import '../pt_application/pt_application_screen.dart';
import 'google_sign_in_button.dart';
import 'auth_repository.dart';

class RegisterScreen extends StatefulWidget {
  /// true = langsung tampilkan formulir Personal Trainer (dari tautan "Daftar sebagai PT").
  final bool startAsTrainer;
  const RegisterScreen({super.key, this.startAsTrainer = false});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  static const String _memberLabel = 'User / Member';
  static const String _trainerLabel = 'Personal Trainer (PT)';

  final _authRepo = AuthRepository();
  late String _role =
      widget.startAsTrainer ? _trainerLabel : _memberLabel;

  bool get _isTrainer => _role == _trainerLabel;

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().length < 2 ||
        !_email.text.contains('@') ||
        _password.text.length < 6) {
      setState(() => _error = 'Isi nama, email yang valid, dan password min. 6 karakter.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final user = await _authRepo.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        phone: _phone.text,
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRouter.homeFor(user.role),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = errorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_isTrainer)
            TextButton(
              onPressed: () => Navigator.pushNamed(context, AppRouter.ptStatus),
              child: const Text('Cek status',
                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Daftar Akun',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                _isTrainer
                    ? 'Lengkapi data & berkas, lalu tunggu verifikasi Superadmin.'
                    : 'Buat akun untuk mulai perjalanan fitness kamu.',
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 24),
              const Text(
                'Daftar Sebagai',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _role,
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down, color: Colors.black54),
                    items: const [_memberLabel, _trainerLabel]
                        .map(
                          (r) => DropdownMenuItem<String>(
                            value: r,
                            child: Text(
                              r,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _role = v;
                        _error = null;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (_isTrainer)
                const PtApplicationForm()
              else ...[
              AppTextField(
                controller: _name,
                label: 'Nama Lengkap',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _email,
                label: 'Email',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _phone,
                label: 'No. HP (opsional)',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _password,
                label: 'Password (min. 6 karakter)',
                icon: Icons.lock_outline,
                obscure: true,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ],
              const SizedBox(height: 28),
              AppButton(label: 'Daftar', loading: _submitting, onPressed: _submit),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('atau', style: TextStyle(color: Colors.grey, fontSize: 12.5)),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 14),
              GoogleSignInButton(
                label: 'Daftar dengan Google',
                onError: (m) => setState(() => _error = m),
              ),
              ],
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
