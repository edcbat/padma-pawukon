/// Pure cycle arithmetic only. It does not assign a historical epoch/date.
/// A verified anchor and pakem table are required for calendar conversion.
class CycleMath {
  static int normalizePawukonIndex(int total) {
    if (total < 1) throw ArgumentError('Total harus >= 1');
    return ((total - 1) % 210) + 1;
  }

  static int wukuNumberFromIndex(int index) {
    if (index < 1 || index > 210) throw ArgumentError('Indeks harus 1..210');
    return ((index - 1) ~/ 7) + 1;
  }

  static int dayWithinWuku(int index) {
    if (index < 1 || index > 210) throw ArgumentError('Indeks harus 1..210');
    return ((index - 1) % 7) + 1;
  }

  /// Requires a trusted anchor position to map a civil date.
  static int advanceIndex(int anchorIndex, int days) {
    if (anchorIndex < 1 || anchorIndex > 210) {
      throw ArgumentError('Anchor harus 1..210');
    }
    return normalizePawukonIndex(anchorIndex + days);
  }
}
