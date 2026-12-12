import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/services/pawukon_date_engine.dart';

void main() {
  test('BMKG anchor is Minggu Pon, first day of Wuku 14 Mandasia', () {
    final r = PawukonDateEngine.calculate(DateTime(2025, 12, 7));
    expect(r.weekday, 'Minggu');
    expect(r.pasaran, 'Pon');
    expect(r.wuku, 'Mandasia');
    expect(r.wukuNumber, 14);
    expect(r.dayWithinWuku, 1);
    expect(r.position210, 92);
  });

  test('next wuku boundary is Minggu Kliwon, Wuku 15 Julung Pujud', () {
    final r = PawukonDateEngine.calculate(DateTime(2025, 12, 14));
    expect(r.weekday, 'Minggu');
    expect(r.pasaran, 'Kliwon');
    expect(r.wuku, 'Julung Pujud');
    expect(r.wukuNumber, 15);
    expect(r.dayWithinWuku, 1);
  });

  test('12 December 2026 is Sabtu Pon, Wuku Gumbreg day 7', () {
    final r = PawukonDateEngine.calculate(DateTime(2026, 12, 12));
    expect(r.weekday, 'Sabtu');
    expect(r.pasaran, 'Pon');
    expect(r.wuku, 'Gumbreg');
    expect(r.wukuNumber, 6);
    expect(r.dayWithinWuku, 7);
    expect(r.position210, 42);
    expect(r.wukuStartDate, DateTime(2026, 12, 6));
    expect(r.wukuEndDate, DateTime(2026, 12, 12));
  });

  test('35-day weton cycle repeats', () {
    final first = PawukonDateEngine.calculate(DateTime(2025, 12, 7));
    final next = PawukonDateEngine.calculate(DateTime(2026, 1, 11));
    expect(next.weekday, first.weekday);
    expect(next.pasaran, first.pasaran);
  });

  test('documented Tuesday Wage personal-naas example', () {
    final birth = PawukonDateEngine.calculate(DateTime(2025, 12, 23));
    expect(birth.weekday, 'Selasa');
    expect(birth.pasaran, 'Wage');
    expect(birth.neptuTotal, 7);
    final naas = PawukonDateEngine.calculatePersonalNaas(birth);
    expect(naas.date, DateTime(2025, 12, 29));
    expect(naas.weekday, 'Senin');
    expect(naas.pasaran, 'Kliwon');
  });

  test('210-day wuku cycle repeats', () {
    final first = PawukonDateEngine.calculate(DateTime(2025, 12, 7));
    final again = PawukonDateEngine.calculate(DateTime(2026, 7, 5));
    expect(again.wuku, first.wuku);
    expect(again.weekday, first.weekday);
    expect(again.pasaran, first.pasaran);
  });
}
