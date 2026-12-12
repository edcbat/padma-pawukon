import '../data/reference_data.dart';

class NeptuService {
  static int weton(String weekday, String pasaran) {
    final a = weekdayNeptu[weekday];
    final b = pasaranNeptu[pasaran];
    if (a == null || b == null) throw ArgumentError('Hari/pasaran tidak dikenal');
    return a + b;
  }
}
