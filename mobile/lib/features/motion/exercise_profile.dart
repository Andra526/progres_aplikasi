import 'dart:math' as math;

import 'pose_models.dart';

/// Sendi yang diamati untuk menghitung repetisi.
enum JointKind { elbow, knee, hip }

/// Cara mendeteksi satu jenis gerakan: sendi apa yang dilihat dan sudut
/// "tertekuk" ([lo]) serta "lurus" ([hi]) dalam derajat.
class ExerciseProfile {
  final String label;
  final JointKind joint;
  final double lo;
  final double hi;

  /// true bila nama gerakan tidak dikenali (memakai perkiraan sudut siku).
  final bool generic;

  const ExerciseProfile({
    required this.label,
    required this.joint,
    required this.lo,
    required this.hi,
    this.generic = false,
  });

  /// Tiga titik (pangkal, sendi, ujung) untuk sisi kiri / kanan.
  List<int> get leftTriple => switch (joint) {
    JointKind.elbow => [Lm.leftShoulder, Lm.leftElbow, Lm.leftWrist],
    JointKind.knee => [Lm.leftHip, Lm.leftKnee, Lm.leftAnkle],
    JointKind.hip => [Lm.leftShoulder, Lm.leftHip, Lm.leftKnee],
  };

  List<int> get rightTriple => switch (joint) {
    JointKind.elbow => [Lm.rightShoulder, Lm.rightElbow, Lm.rightWrist],
    JointKind.knee => [Lm.rightHip, Lm.rightKnee, Lm.rightAnkle],
    JointKind.hip => [Lm.rightShoulder, Lm.rightHip, Lm.rightKnee],
  };
}

/// Pilih cara deteksi dari NAMA gerakan yang disusun PT.
ExerciseProfile profileFor(String exercise) {
  final n = exercise.toLowerCase();
  bool has(List<String> keys) => keys.any(n.contains);

  if (has(['squat', 'lunge', 'leg press', 'leg extension', 'leg curl', 'hack', 'step up', 'step-up', 'jongkok'])) {
    return const ExerciseProfile(label: 'sudut lutut', joint: JointKind.knee, lo: 105, hi: 155);
  }
  if (has(['deadlift', 'romanian', 'rdl', 'good morning', 'hip thrust', 'back extension', 'hyperextension'])) {
    return const ExerciseProfile(label: 'sudut pinggul', joint: JointKind.hip, lo: 120, hi: 160);
  }
  if (has(['curl', 'bicep'])) {
    return const ExerciseProfile(label: 'sudut siku', joint: JointKind.elbow, lo: 75, hi: 140);
  }
  if (has(['push', 'bench', 'press', 'dip', 'tricep', 'skull', 'extension', 'pull', 'row', 'chin', 'face'])) {
    return const ExerciseProfile(label: 'sudut siku', joint: JointKind.elbow, lo: 100, hi: 150);
  }
  return const ExerciseProfile(
    label: 'sudut siku (perkiraan)',
    joint: JointKind.elbow,
    lo: 100,
    hi: 150,
    generic: true,
  );
}

/// Kelas model AI yang sesuai dengan NAMA gerakan, atau null bila gerakan itu
/// tidak termasuk 4 kelas model (squat, push_up, barbell_bicep_curl, shoulder_press).
String? aiLabelFor(String exercise) {
  final n = exercise.toLowerCase();
  bool has(List<String> keys) => keys.any(n.contains);
  if (has(['squat'])) return 'squat';
  if (has(['push up', 'push-up', 'pushup', 'push_up'])) return 'push_up';
  if (has(['shoulder press', 'overhead press', 'military press', 'arnold press'])) return 'shoulder_press';
  if (has(['curl']) && !has(['leg', 'hamstring', 'wrist'])) return 'barbell_bicep_curl';
  return null;
}

/// Sudut di titik [b] antara garis b→a dan b→c, dalam derajat (0..180).
double angleDeg(BodyPoint a, BodyPoint b, BodyPoint c) {
  final v1x = a.x - b.x;
  final v1y = a.y - b.y;
  final v2x = c.x - b.x;
  final v2y = c.y - b.y;
  final m = math.sqrt(v1x * v1x + v1y * v1y) * math.sqrt(v2x * v2x + v2y * v2y);
  if (m == 0) return 180;
  final cosv = ((v1x * v2x + v1y * v2y) / m).clamp(-1.0, 1.0).toDouble();
  return math.acos(cosv) * 180 / math.pi;
}

/// Target repetisi per set yang dibaca dari teks seperti "8-10" atau "12".
class RepTarget {
  final int min;
  final int max;

  /// true untuk gerakan berbasis waktu ("30 dtk"), belum bisa dihitung.
  final bool timed;

  const RepTarget({required this.min, required this.max, this.timed = false});
}

RepTarget parseReps(String raw) {
  final s = raw.toLowerCase();
  final timed = RegExp(r'(dtk|detik|sec|menit)').hasMatch(s);
  final nums = RegExp(r'\d+').allMatches(s).map((m) => int.parse(m.group(0)!)).toList();
  if (timed || nums.isEmpty) return RepTarget(min: 10, max: 10, timed: timed);
  var a = nums.first;
  var b = nums.length > 1 ? nums[1] : nums.first;
  if (a > b) {
    final t = a;
    a = b;
    b = t;
  }
  a = a.clamp(1, 100).toInt();
  b = b.clamp(a, 100).toInt();
  return RepTarget(min: a, max: b);
}
