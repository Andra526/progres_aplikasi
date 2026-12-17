import 'exercise_profile.dart';
import 'pose_models.dart';

/// Menghitung repetisi dari sudut sendi.
///
/// Sudut dihaluskan, lalu dibaca sebagai dua fase: "tertekuk" (<= lo) dan
/// "lurus" (>= hi). Satu repetisi = fase awal -> fase lawan -> kembali ke fase
/// awal. Cara ini berlaku untuk semua gerakan (push-up, squat, curl, row, dst)
/// tanpa perlu tahu gerakan dimulai dari posisi lurus atau tertekuk.
class RepCounter {
  RepCounter(this.profile);

  final ExerciseProfile profile;

  /// Jeda minimum antar pergantian fase (ms) agar getaran tidak terhitung.
  static const int minPhaseGapMs = 250;

  /// Seberapa cepat sudut mengikuti pengukuran terbaru (0..1).
  static const double smoothing = 0.4;

  /// Titik dianggap terlihat bila yakinnya minimal segini.
  static const double minVisibility = 0.5;

  double? _angle;
  bool? _isHigh; // null = belum ada fase
  int _flips = 0;
  int _lastFlipMs = -1 << 30;

  int reps = 0;
  bool bodyVisible = false;

  /// Sudut sendi terkini (sudah dihaluskan), null bila belum terlihat.
  double? get angle => _angle;

  void reset() {
    _angle = null;
    _isHigh = null;
    _flips = 0;
    _lastFlipMs = -1 << 30;
    reps = 0;
    bodyVisible = false;
  }

  /// Masukkan satu bingkai. Mengembalikan true bila ada repetisi BARU.
  bool update(PoseFrame? frame, {required int nowMs}) {
    final measured = frame == null ? null : _measure(frame);
    if (measured == null) {
      bodyVisible = false;
      return false;
    }
    bodyVisible = true;
    final prev = _angle;
    final a = prev == null ? measured : prev + (measured - prev) * smoothing;
    _angle = a;

    final bool? nowHigh = a >= profile.hi
        ? true
        : a <= profile.lo
        ? false
        : null;
    if (nowHigh == null) return false; // di antara dua ambang: belum berubah

    if (_isHigh == null) {
      _isHigh = nowHigh; // fase awal
      _lastFlipMs = nowMs;
      return false;
    }
    if (nowHigh == _isHigh) return false;
    if (nowMs - _lastFlipMs < minPhaseGapMs) return false;

    _isHigh = nowHigh;
    _lastFlipMs = nowMs;
    _flips++;
    if (_flips.isEven) {
      reps++;
      return true;
    }
    return false;
  }

  /// Sudut sisi tubuh yang paling terlihat, atau null bila tidak ada.
  double? _measure(PoseFrame f) {
    final l = _sideAngle(f, profile.leftTriple);
    final r = _sideAngle(f, profile.rightTriple);
    if (l == null) return r?.$1;
    if (r == null) return l.$1;
    return l.$2 >= r.$2 ? l.$1 : r.$1;
  }

  /// (sudut, keyakinan terendah) untuk satu sisi, atau null bila kurang jelas.
  (double, double)? _sideAngle(PoseFrame f, List<int> t) {
    if (f.points.length <= t.reduce((a, b) => a > b ? a : b)) return null;
    final a = f.points[t[0]];
    final b = f.points[t[1]];
    final c = f.points[t[2]];
    final vis = [a.visibility, b.visibility, c.visibility].reduce((x, y) => x < y ? x : y);
    if (vis < minVisibility) return null;
    return (angleDeg(a, b, c), vis);
  }
}
