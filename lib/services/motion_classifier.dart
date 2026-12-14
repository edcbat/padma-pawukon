import 'dart:ui';

class MotionAnalysis {
  final String gesture;
  final String movement;
  final double intensity;
  final Map<String, Offset> points;

  const MotionAnalysis({
    required this.gesture,
    required this.movement,
    required this.intensity,
    required this.points,
  });
}

/// Heuristic labels for visible body movement only.
/// This does not infer intent, personality, health or emotional state.
class MotionClassifier {
  MotionClassifier._();

  static MotionAnalysis analyze({
    required Map<String, Offset> current,
    Map<String, Offset>? previous,
  }) {
    if (current.isEmpty) {
      return const MotionAnalysis(
        gesture: 'Tubuh belum terdeteksi',
        movement: 'Atur posisi hingga tubuh terlihat',
        intensity: 0,
        points: {},
      );
    }

    final leftShoulder = current['leftShoulder'];
    final rightShoulder = current['rightShoulder'];
    final leftWrist = current['leftWrist'];
    final rightWrist = current['rightWrist'];

    final leftRaised = leftShoulder != null &&
        leftWrist != null &&
        leftWrist.dy < leftShoulder.dy - 0.025;
    final rightRaised = rightShoulder != null &&
        rightWrist != null &&
        rightWrist.dy < rightShoulder.dy - 0.025;

    String gesture;
    if (leftRaised && rightRaised) {
      gesture = 'Kedua lengan terangkat';
    } else if (leftRaised) {
      gesture = 'Lengan kiri terangkat';
    } else if (rightRaised) {
      gesture = 'Lengan kanan terangkat';
    } else if (leftShoulder != null &&
        rightShoulder != null &&
        leftWrist != null &&
        rightWrist != null) {
      final shoulderWidth =
          (rightShoulder.dx - leftShoulder.dx).abs();
      final wristWidth = (rightWrist.dx - leftWrist.dx).abs();
      gesture = shoulderWidth > 0 && wristWidth > shoulderWidth * 1.55
          ? 'Kedua lengan terbuka'
          : 'Postur tubuh terdeteksi';
    } else {
      gesture = 'Postur sebagian terdeteksi';
    }

    if (previous == null || previous.isEmpty) {
      return MotionAnalysis(
        gesture: gesture,
        movement: 'Mengukur gerakan…',
        intensity: 0,
        points: Map.unmodifiable(current),
      );
    }

    double totalDistance = 0;
    var compared = 0;
    for (final entry in current.entries) {
      final old = previous[entry.key];
      if (old == null) continue;
      final dx = entry.value.dx - old.dx;
      final dy = entry.value.dy - old.dy;
      totalDistance += (dx * dx + dy * dy).sqrt();
      compared++;
    }

    final average = compared == 0 ? 0.0 : totalDistance / compared;
    final intensity = (average * 12).clamp(0.0, 1.0).toDouble();
    final movement = compared == 0
        ? 'Mengukur gerakan…'
        : average >= 0.012
            ? 'Gerakan terdeteksi'
            : 'Relatif stabil';

    return MotionAnalysis(
      gesture: gesture,
      movement: movement,
      intensity: intensity,
      points: Map.unmodifiable(current),
    );
  }
}

extension on double {
  double sqrt() {
    if (this <= 0) return 0;
    var x = this;
    var next = (x + 1) / 2;
    while ((next - x).abs() > 0.000001) {
      x = next;
      next = (x + this / x) / 2;
    }
    return x;
  }
}
