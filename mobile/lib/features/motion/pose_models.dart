/// Satu titik tubuh hasil deteksi pose.
///
/// [x] dan [y] dalam satuan yang sama pada kedua sumbu (piksel), supaya sudut
/// sendi yang dihitung tidak terdistorsi oleh rasio layar.
class BodyPoint {
  final double x;
  final double y;

  /// 0..1: seberapa yakin titik ini benar-benar terlihat kamera.
  final double visibility;

  const BodyPoint(this.x, this.y, this.visibility);
}

/// Satu bingkai hasil deteksi: 33 titik tubuh urutan BlazePose
/// (sama untuk MediaPipe di Chrome dan ML Kit di Android).
class PoseFrame {
  final List<BodyPoint> points;
  const PoseFrame(this.points);

  /// Dari 17 titik COCO/YOLO ([x, y, yakin], x dan y 0..1 terhadap lebar/tinggi
  /// gambar [w] x [h]) ke format 33 titik BlazePose yang dipakai penghitung rep.
  factory PoseFrame.fromCoco(List<List<double>> kp, double w, double h) {
    final pts = List<BodyPoint>.filled(33, const BodyPoint(0, 0, 0));
    const cocoToBlaze = {
      0: 0,
      5: 11, 6: 12, // bahu
      7: 13, 8: 14, // siku
      9: 15, 10: 16, // pergelangan tangan
      11: 23, 12: 24, // pinggul
      13: 25, 14: 26, // lutut
      15: 27, 16: 28, // pergelangan kaki
    };
    cocoToBlaze.forEach((coco, blaze) {
      final k = kp[coco];
      pts[blaze] = BodyPoint(k[0] * w, k[1] * h, k[2]);
    });
    return PoseFrame(pts);
  }
}

/// Nomor titik BlazePose yang dipakai.
class Lm {
  Lm._();
  static const int leftShoulder = 11;
  static const int rightShoulder = 12;
  static const int leftElbow = 13;
  static const int rightElbow = 14;
  static const int leftWrist = 15;
  static const int rightWrist = 16;
  static const int leftHip = 23;
  static const int rightHip = 24;
  static const int leftKnee = 25;
  static const int rightKnee = 26;
  static const int leftAnkle = 27;
  static const int rightAnkle = 28;
}

/// Pasangan garis kerangka yang digambar di atas kamera (Android).
const List<List<int>> kSkeleton = [
  [11, 12], [11, 13], [13, 15], [12, 14], [14, 16],
  [11, 23], [12, 24], [23, 24],
  [23, 25], [25, 27], [24, 26], [26, 28],
];
