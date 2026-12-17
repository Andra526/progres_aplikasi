import 'package:flutter/material.dart';

import '../../core/errors/error_message.dart';
import '../authentication/session_controller.dart';
import 'profile_repository.dart';

/// Dialog ubah nama dan nomor HP. Mengembalikan true jika berhasil disimpan.
/// [isTrainer]: nomor wajib diisi karena dipakai member untuk chat via WhatsApp.
Future<bool> showEditProfileDialog(BuildContext context, {bool isTrainer = false}) async {
  final user = session.user;
  final name = TextEditingController(text: user?.name ?? '');
  final phone = TextEditingController(text: user?.phone ?? '');
  String? error;
  bool saving = false;

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('Ubah Data Pribadi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Nama lengkap'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: isTrainer ? 'No. WhatsApp' : 'No. HP',
                helperText: isTrainer
                    ? 'Dipakai member saat menekan "Chat via WhatsApp"'
                    : null,
                helperMaxLines: 2,
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Text(error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
            ),
            onPressed: saving
                ? null
                : () async {
                    final newName = name.text.trim();
                    if (newName.length < 2) {
                      setDialogState(() => error = 'Nama minimal 2 karakter.');
                      return;
                    }
                    final newPhone = phone.text.trim();
                    if (isTrainer && newPhone.isEmpty) {
                      setDialogState(() => error = 'Nomor WhatsApp wajib diisi.');
                      return;
                    }
                    if (newPhone.isNotEmpty &&
                        !RegExp(r'^[0-9+\-\s]{8,16}$').hasMatch(newPhone)) {
                      setDialogState(() => error = 'No. HP tidak valid (8-16 digit).');
                      return;
                    }
                    setDialogState(() {
                      saving = true;
                      error = null;
                    });
                    try {
                      await ProfileRepository().updateMe(
                        name: newName,
                        phone: phone.text.trim().isEmpty ? null : phone.text.trim(),
                      );
                      if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                    } catch (e) {
                      setDialogState(() {
                        saving = false;
                        error = errorMessage(e);
                      });
                    }
                  },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );

  name.dispose();
  phone.dispose();
  return result ?? false;
}
