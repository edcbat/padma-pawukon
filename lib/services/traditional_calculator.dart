class TraditionalResult {
  final int rawTotal;
  final int pawukonIndex;
  const TraditionalResult(this.rawTotal, this.pawukonIndex);
}

/// Configurable rendering of a research formula. Source tables must be verified.
class TraditionalCalculator {
  static TraditionalResult calculate({
    required int dayOfMonth,
    required int monthNeptu,
    required int centuryNeptu,
    required int yearNeptu,
  }) {
    if (dayOfMonth < 1 || dayOfMonth > 31) {
      throw ArgumentError('Tanggal harus 1 sampai 31.');
    }
    final total = dayOfMonth + monthNeptu + centuryNeptu + yearNeptu;
    return TraditionalResult(total, ((total - 1) % 210) + 1);
  }
}
