import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'food_scan_service.dart';

/// Layar "Scan Makanan" bergaya pemindai QRIS: bingkai di tengah, tombol
/// kamera dan galeri di bawah. Hasil kalori saat ini masih data contoh.
class FoodScanScreen extends StatefulWidget {
  const FoodScanScreen({super.key});

  @override
  State<FoodScanScreen> createState() => _FoodScanScreenState();
}

class _FoodScanScreenState extends State<FoodScanScreen> {
  final _picker = ImagePicker();
  final _service = FoodScanService();

  Uint8List? _image;
  FoodScanResult? _result;
  bool _analyzing = false;

  Future<void> _pick(ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _image = bytes;
        _result = null;
        _analyzing = true;
      });
      final result = await _service.analyze(bytes);
      if (!mounted) return;
      setState(() {
        _result = result;
        _analyzing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _analyzing = false);
      messenger.showSnackBar(SnackBar(
        content: Text(source == ImageSource.camera
            ? 'Kamera tidak bisa dibuka. Periksa izin kamera atau pilih dari galeri.'
            : 'Gambar tidak bisa dibuka.'),
      ));
    }
  }

  void _reset() => setState(() {
        _image = null;
        _result = null;
        _analyzing = false;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111111),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text('Scan Makanan',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),
            Text(
              _image == null
                  ? 'Arahkan kamera ke makanan Anda'
                  : (_analyzing ? 'Menghitung perkiraan kalori...' : 'Hasil perkiraan'),
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
            Expanded(child: Center(child: _frame())),
            if (_result != null) _resultCard(_result!),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _frame() {
    const size = 280.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              width: size - 16,
              height: size - 16,
              child: _image == null
                  ? Container(
                      color: Colors.white10,
                      child: const Icon(Icons.restaurant_menu,
                          color: Colors.white24, size: 72),
                    )
                  : Image.memory(_image!, fit: BoxFit.cover),
            ),
          ),
          if (_analyzing)
            Container(
              width: size - 16,
              height: size - 16,
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
          CustomPaint(size: const Size(size, size), painter: _CornerPainter()),
        ],
      ),
    );
  }

  Widget _resultCard(FoodScanResult r) {
    Widget macro(String label, String value, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(value,
                    style: TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16, color: color)),
                const SizedBox(height: 2),
                Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
          ),
        );

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.name,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(r.portion,
                        style: const TextStyle(color: Colors.grey, fontSize: 13)),
                  ],
                ),
              ),
              Text('${r.calories}',
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
              const SizedBox(width: 4),
              const Text('kkal', style: TextStyle(color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              macro('Protein', '${r.proteinG.toStringAsFixed(0)} g', Colors.blue),
              const SizedBox(width: 8),
              macro('Karbo', '${r.carbsG.toStringAsFixed(0)} g', Colors.orange),
              const SizedBox(width: 8),
              macro('Lemak', '${r.fatG.toStringAsFixed(0)} g', Colors.redAccent),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Data contoh: analisis makanan belum terhubung ke model.',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 8, 32, 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _roundButton(Icons.photo_library_outlined, 'Galeri',
              () => _pick(ImageSource.gallery)),
          InkWell(
            onTap: _analyzing ? null : () => _pick(ImageSource.camera),
            customBorder: const CircleBorder(),
            child: Container(
              width: 78,
              height: 78,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.photo_camera, color: Colors.black, size: 30),
              ),
            ),
          ),
          _image == null
              ? const SizedBox(width: 56)
              : _roundButton(Icons.refresh, 'Ulang', _reset),
        ],
      ),
    );
  }

  Widget _roundButton(IconData icon, String label, VoidCallback onTap) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: _analyzing ? null : onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Colors.white12,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }
}

/// Empat sudut bingkai ala pemindai QRIS.
class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const len = 38.0;
    const r = 22.0;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, len)..lineTo(0, r)..quadraticBezierTo(0, 0, r, 0)..lineTo(len, 0)
      ..moveTo(w - len, 0)..lineTo(w - r, 0)..quadraticBezierTo(w, 0, w, r)..lineTo(w, len)
      ..moveTo(w, h - len)..lineTo(w, h - r)..quadraticBezierTo(w, h, w - r, h)..lineTo(w - len, h)
      ..moveTo(len, h)..lineTo(r, h)..quadraticBezierTo(0, h, 0, h - r)..lineTo(0, h - len);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
