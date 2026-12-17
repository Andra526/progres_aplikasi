import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfit/features/motion/exercise_profile.dart';
import 'package:gymfit/features/motion/motion_session.dart';
import 'package:gymfit/features/motion/pose_models.dart';
import 'package:gymfit/features/motion/rep_counter.dart';

/// Bingkai sintetis: siku kiri & kanan membentuk sudut [deg].
PoseFrame elbowFrame(double deg, {double vis = 0.9}) {
  final pts = List<BodyPoint>.generate(33, (_) => BodyPoint(0, 0, 0));
  final r = deg * math.pi / 180;
  void side(int s, int e, int w, double dx) {
    pts[s] = BodyPoint(dx, 0, vis);
    pts[e] = BodyPoint(dx, 100, vis);
    pts[w] = BodyPoint(dx + 100 * math.sin(r), 100 - 100 * math.cos(r), vis);
  }

  side(Lm.leftShoulder, Lm.leftElbow, Lm.leftWrist, 100);
  side(Lm.rightShoulder, Lm.rightElbow, Lm.rightWrist, 300);
  return PoseFrame(pts);
}

void main() {
  test('profileFor memilih sendi yang tepat', () {
    expect(profileFor('Barbell Squat').joint, JointKind.knee);
    expect(profileFor('Bench Press').joint, JointKind.elbow);
    expect(profileFor('Lat Pulldown').joint, JointKind.elbow);
    expect(profileFor('Romanian Deadlift').joint, JointKind.hip);
    expect(profileFor('Bicep Curl').lo, 75);
    expect(profileFor('Gerakan Aneh').generic, true);
  });

  test('parseReps', () {
    expect(parseReps('8-10').min, 8);
    expect(parseReps('8-10').max, 10);
    expect(parseReps('12').max, 12);
    expect(parseReps('30 dtk').timed, true);
  });

  test('angleDeg siku lurus dan tertekuk', () {
    final f = elbowFrame(170);
    expect(angleDeg(f.points[11], f.points[13], f.points[15]), closeTo(170, 1));
    final g = elbowFrame(60);
    expect(angleDeg(g.points[11], g.points[13], g.points[15]), closeTo(60, 1));
  });

  test('RepCounter menghitung 5 repetisi', () {
    final c = RepCounter(profileFor('Push Up'));
    var t = 0;
    var counted = 0;
    // 5 siklus: lurus -> tertekuk -> lurus
    for (var rep = 0; rep < 5; rep++) {
      for (final deg in [170.0, 140, 110, 80, 80, 110, 140, 170]) {
        for (var k = 0; k < 4; k++) {
          t += 60;
          if (c.update(elbowFrame(deg.toDouble()), nowMs: t)) counted++;
        }
      }
    }
    expect(counted, 5);
    expect(c.reps, 5);
  });

  test('Getaran kecil di antara ambang tidak terhitung', () {
    final c = RepCounter(profileFor('Push Up'));
    var t = 0;
    for (var i = 0; i < 100; i++) {
      t += 40;
      c.update(elbowFrame(i.isEven ? 120.0 : 135.0), nowMs: t);
    }
    expect(c.reps, 0);
  });

  test('Tubuh tidak terlihat tidak menghitung', () {
    final c = RepCounter(profileFor('Push Up'));
    expect(c.update(elbowFrame(170, vis: 0.1), nowMs: 100), false);
    expect(c.bodyVisible, false);
    expect(c.update(null, nowMs: 200), false);
  });

  test('MotionSession: 2 set lalu selesai', () {
    final s = MotionSession(
      profile: profileFor('Push Up'),
      target: const RepTarget(min: 2, max: 2),
      totalSets: 2,
      restSeconds: 2,
    );
    var t = 0;
    s.start(t);
    expect(s.phase, SessionPhase.countdown);
    t += 3100;
    s.tick(t);
    expect(s.phase, SessionPhase.active);

    void doReps(int n) {
      for (var rep = 0; rep < n; rep++) {
        for (final deg in [170.0, 140, 110, 80, 80, 110, 140, 170]) {
          for (var k = 0; k < 4; k++) {
            t += 60;
            s.onFrame(elbowFrame(deg.toDouble()), t);
          }
        }
      }
    }

    doReps(2);
    expect(s.phase, SessionPhase.rest);
    t += 2100;
    s.tick(t);
    expect(s.phase, SessionPhase.active);
    expect(s.currentSet, 2);
    doReps(2);
    expect(s.finished, true);
  });

  test('MotionSession: set selesai bila diam setelah mencapai batas bawah', () {
    final s = MotionSession(
      profile: profileFor('Push Up'),
      target: const RepTarget(min: 1, max: 5),
      totalSets: 1,
      restSeconds: 0,
    );
    var t = 0;
    s.start(t);
    t += 3100;
    s.tick(t);
    for (final deg in [170.0, 140, 110, 80, 80, 110, 140, 170]) {
      for (var k = 0; k < 4; k++) {
        t += 60;
        s.onFrame(elbowFrame(deg.toDouble()), t);
      }
    }
    expect(s.reps, 1);
    t += 5200;
    s.tick(t);
    expect(s.finished, true);
  });

  test('aiLabelFor memetakan nama gerakan ke kelas model AI', () {
    expect(aiLabelFor('Barbell Squat'), 'squat');
    expect(aiLabelFor('Push Up'), 'push_up');
    expect(aiLabelFor('Triceps Pushdown'), null);
    expect(aiLabelFor('Dumbbell Shoulder Press'), 'shoulder_press');
    expect(aiLabelFor('Bench Press'), null);
    expect(aiLabelFor('Leg Curl'), null);
    expect(aiLabelFor('Bicep Curl'), 'barbell_bicep_curl');
  });

  test('PoseFrame.fromCoco memetakan titik COCO ke BlazePose', () {
    final kp = List<List<double>>.generate(17, (i) => [i / 20, i / 40, 0.9]);
    final f = PoseFrame.fromCoco(kp, 200, 100);
    expect(f.points.length, 33);
    // bahu kiri COCO 5 -> BlazePose 11
    expect(f.points[Lm.leftShoulder].x, closeTo(5 / 20 * 200, 1e-9));
    expect(f.points[Lm.leftShoulder].y, closeTo(5 / 40 * 100, 1e-9));
    // pergelangan kaki kanan COCO 16 -> BlazePose 28
    expect(f.points[Lm.rightAnkle].x, closeTo(16 / 20 * 200, 1e-9));
    expect(f.points[Lm.rightAnkle].visibility, 0.9);
  });

  test('Repetisi tidak dihitung bila AI yakin gerakannya salah', () {
    final s = MotionSession(
      profile: profileFor('Push Up'),
      target: const RepTarget(min: 5, max: 5),
      totalSets: 1,
      restSeconds: 0,
      expectedLabel: 'push_up',
    );
    var t = 0;
    s.start(t);
    t += 3100;
    s.tick(t);

    void oneRep() {
      for (final deg in [170.0, 140, 110, 80, 80, 110, 140, 170]) {
        for (var k = 0; k < 4; k++) {
          t += 60;
          s.onFrame(elbowFrame(deg.toDouble()), t);
        }
      }
    }

    s.setAi('squat', 0.95); // AI yakin: ini squat, bukan push-up
    expect(s.aiMismatch, true);
    oneRep();
    expect(s.reps, 0);

    s.setAi(null, 0); // AI belum yakin -> tetap dihitung
    oneRep();
    expect(s.reps, 1);

    s.setAi('push_up', 0.9); // cocok -> dihitung
    expect(s.aiMismatch, false);
    oneRep();
    expect(s.reps, 2);
  });
}
