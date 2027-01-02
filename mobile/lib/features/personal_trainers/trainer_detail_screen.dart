import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../shared/widgets/action_button.dart';

import '../../shared/widgets/network_thumb.dart';
import '../../shared/widgets/mascot.dart';
import '../bookings/create_booking_screen.dart';
import 'trainer.dart';
import 'trainer_repository.dart';

class TrainerDetailScreen extends StatelessWidget {
  final Trainer trainer;
  const TrainerDetailScreen({super.key, required this.trainer});

  Future<void> _openWhatsApp(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    // Ambil data terbaru dari server: bila PT mengganti nomornya, yang dipakai nomor baru.
    Trainer latest = trainer;
    try {
      latest = await TrainerRepository().getById(trainer.id);
    } catch (_) {
      // offline / gagal: pakai data yang sudah ada
    }
    final number = latest.whatsappNumber;
    if (number == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Nomor WhatsApp trainer belum tersedia.')),
      );
      return;
    }
    final text = Uri.encodeComponent(
      'Halo ${trainer.name}, saya tertarik booking sesi latihan di GymFit.',
    );
    final uri = Uri.parse('https://wa.me/$number?text=$text');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tidak bisa membuka WhatsApp.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          trainer.name,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Center(
              child: NetworkThumb(
                url: trainer.photoUrl ?? '',
                width: 120,
                height: 120,
                radius: 20,
                fallbackIcon: Icons.person,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              trainer.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              trainer.specialization,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on, color: Colors.redAccent, size: 14),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    trainer.gymName,
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.star, color: Colors.amber, size: 20),
                const SizedBox(width: 6),
                Text(
                  '${trainer.rating} (${trainer.reviewsCount} ulasan)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.work_outline, color: Colors.grey, size: 18),
                const SizedBox(width: 6),
                Text(
                  'Pengalaman ${trainer.experienceLabel}',
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Tentang Trainer',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                trainer.bio.isEmpty ? 'Belum ada deskripsi.' : trainer.bio,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 14, height: 1.4),
              ),
            ),
            const SizedBox(height: 28),
            const MascotTip(
              pose: MascotPose.flex,
              title: 'Siap mulai?',
              message: 'Booking sesi pertama dan rasakan latihan terarah bersama personal trainer.',
            ),
            const SizedBox(height: 22),
            ActionButton(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CreateBookingScreen(trainer: trainer),
                  ),
                );
              },
              label: 'Booking Sesi Latihan',
              icon: Icons.event_available_rounded,
              tone: ActionTone.dark,
              height: 54,
              fontSize: 15,
            ),
            const SizedBox(height: 12),
            ActionButton(
              onTap: () => _openWhatsApp(context),
              label: 'Chat via WhatsApp',
              icon: Icons.chat_rounded,
              tone: ActionTone.outline,
              height: 54,
              fontSize: 15,
            ),
          ],
        ),
      ),
    );
  }
}
