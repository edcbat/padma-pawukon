import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/services/motion_classifier.dart';

void main() {
  test('recognizes both arms raised from normalized landmarks', () {
    final result = MotionClassifier.analyze(current: {
      'leftShoulder': const Offset(0.35, 0.35),
      'rightShoulder': const Offset(0.65, 0.35),
      'leftWrist': const Offset(0.25, 0.10),
      'rightWrist': const Offset(0.75, 0.10),
    });
    expect(result.gesture, 'Kedua lengan terangkat');
    expect(result.movement, 'Mengukur gerakan…');
  });

  test('recognizes a single raised arm', () {
    final result = MotionClassifier.analyze(current: {
      'leftShoulder': const Offset(0.35, 0.35),
      'rightShoulder': const Offset(0.65, 0.35),
      'leftWrist': const Offset(0.25, 0.10),
      'rightWrist': const Offset(0.75, 0.60),
    });
    expect(result.gesture, 'Lengan kiri terangkat');
  });

  test('reports normalized movement between frames', () {
    final previous = {
      'leftShoulder': const Offset(0.35, 0.35),
      'rightShoulder': const Offset(0.65, 0.35),
      'leftWrist': const Offset(0.25, 0.50),
      'rightWrist': const Offset(0.75, 0.50),
    };
    final current = {
      'leftShoulder': const Offset(0.40, 0.35),
      'rightShoulder': const Offset(0.70, 0.35),
      'leftWrist': const Offset(0.30, 0.42),
      'rightWrist': const Offset(0.80, 0.42),
    };
    final result = MotionClassifier.analyze(
      current: current,
      previous: previous,
    );
    expect(result.movement, 'Gerakan terdeteksi');
    expect(result.intensity, greaterThan(0));
  });

  test('does not infer movement without a body pose', () {
    final result = MotionClassifier.analyze(current: {});
    expect(result.gesture, 'Tubuh belum terdeteksi');
  });
}
