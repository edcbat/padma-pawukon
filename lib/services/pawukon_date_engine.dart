import '../data/reference_data.dart';

/// Calendar arithmetic anchored to BMKG Almanak 2025:
/// 7 December 2025 = Minggu Pon, first day of Wuku 14 (Mandasia).
class PawukonDateResult {
  final DateTime date;
  final String weekday;
  final String pasaran;
  final int weekdayNeptu;
  final int pasaranNeptu;
  final int neptuTotal;
  final int wukuNumber;
  final String wuku;
  final int dayWithinWuku;
  final int position210;
  final DateTime wukuStartDate;
  final DateTime wukuEndDate;

  const PawukonDateResult({
    required this.date,
    required this.weekday,
    required this.pasaran,
    required this.weekdayNeptu,
    required this.pasaranNeptu,
    required this.neptuTotal,
    required this.wukuNumber,
    required this.wuku,
    required this.dayWithinWuku,
    required this.position210,
    required this.wukuStartDate,
    required this.wukuEndDate,
  });
}

class PawukonDateEngine {
  PawukonDateEngine._();

  static final DateTime anchorDate = DateTime(2025, 12, 7);
  static const int anchorPasaranIndex = 2; // Pon: Legi=0, Pahing=1, Pon=2.
  static const int anchorWukuIndex = 13; // Mandasia, zero based.
  static const String anchorSource =
      'BMKG Almanak 2025: 7 Desember 2025 = Minggu Pon, Wuku 14 Mandasia.';

  static int _mod(int value, int divisor) =>
      ((value % divisor) + divisor) % divisor;

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static int _daysFromAnchor(DateTime value) {
    final dateUtc = DateTime.utc(value.year, value.month, value.day);
    final anchorUtc = DateTime.utc(
      anchorDate.year, anchorDate.month, anchorDate.day);
    return dateUtc.difference(anchorUtc).inDays;
  }

  static PawukonDateResult calculate(DateTime inputDate) {
    final date = _dateOnly(inputDate);
    final days = _daysFromAnchor(date);

    // DateTime.weekday is Monday=1 through Sunday=7.
    final weekday = weekdays[date.weekday % 7];
    final dayValue = weekdayNeptu[weekday];
    if (dayValue == null) {
      throw StateError('Neptu saptawara $weekday belum tersedia.');
    }

    final pasaranIndex = _mod(anchorPasaranIndex + days, pasarans.length);
    final pasaran = pasarans[pasaranIndex];
    final pasaranValue = pasaranNeptu[pasaran];
    if (pasaranValue == null) {
      throw StateError('Neptu pancawara $pasaran belum tersedia.');
    }

    // 30 wuku x 7 days = 210 days.
    final cycleDay = _mod(anchorWukuIndex * 7 + days, 210);
    final wukuNumber = cycleDay ~/ 7 + 1;
    final dayWithinWuku = cycleDay % 7 + 1;
    final wukuStart = date.subtract(
      Duration(days: dayWithinWuku - 1));
    final wukuEnd = wukuStart.add(const Duration(days: 6));

    return PawukonDateResult(
      date: date,
      weekday: weekday,
      pasaran: pasaran,
      weekdayNeptu: dayValue,
      pasaranNeptu: pasaranValue,
      neptuTotal: dayValue + pasaranValue,
      wukuNumber: wukuNumber,
      wuku: wukuNames[wukuNumber - 1],
      dayWithinWuku: dayWithinWuku,
      position210: cycleDay + 1,
      wukuStartDate: wukuStart,
      wukuEndDate: wukuEnd,
    );
  }

  /// One documented regional Wangkès / personal-naas method:
  /// count the birth weton neptu inclusively from the birth date.
  /// UNESA Sidorejo study example: Selasa Wage (7) -> Senin Kliwon.
  /// This is not a universal Javanese rule and is not monthly naas/geb lag.
  static PawukonDateResult calculatePersonalNaas(
      PawukonDateResult birth) {
    return calculate(
      birth.date.add(Duration(days: birth.neptuTotal - 1)),
    );
  }

  static DateTime occurrenceStart(
      int targetWukuNumber, DateTime fromDate) {
    if (targetWukuNumber < 1 || targetWukuNumber > 30) {
      throw ArgumentError('Nomor wuku harus 1 sampai 30.');
    }
    final current = calculate(fromDate);
    final weeksAhead =
        _mod(targetWukuNumber - current.wukuNumber, 30);
    return current.wukuStartDate.add(Duration(days: weeksAhead * 7));
  }
}
