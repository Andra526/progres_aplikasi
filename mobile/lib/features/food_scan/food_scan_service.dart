import 'dart:typed_data';

/// Hasil perkiraan gizi dari satu foto makanan.
class FoodScanResult {
  final String name;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String portion;

  const FoodScanResult({
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.portion,
  });
}

/// Penghubung ke model pengenal makanan. Saat ini HANYA tampilan: hasil
/// yang dikembalikan adalah data contoh.
///
/// Untuk menyambungkan nanti, ganti isi [analyze] (kirim [imageBytes] ke
/// backend/model lalu ubah jawabannya menjadi [FoodScanResult]).
class FoodScanService {
  Future<FoodScanResult> analyze(Uint8List imageBytes) async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    return const FoodScanResult(
      name: 'Contoh: Nasi Goreng Ayam',
      calories: 550,
      proteinG: 22,
      carbsG: 68,
      fatG: 20,
      portion: '1 porsi (± 300 g)',
    );
  }
}
