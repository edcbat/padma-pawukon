import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/services/traditional_calculator.dart';

void main() {
  test('normalizes total to Pawukon index 1..210', () {
    final r = TraditionalCalculator.calculate(
      dayOfMonth: 17, monthNeptu: 151, centuryNeptu: 180, yearNeptu: 33);
    expect(r.rawTotal, 381);
    expect(r.pawukonIndex, 171);
  });

  test('210 maps to 210, 211 maps to 1', () {
    expect(TraditionalCalculator.calculate(dayOfMonth: 1, monthNeptu: 209,
      centuryNeptu: 0, yearNeptu: 0).pawukonIndex, 210);
    expect(TraditionalCalculator.calculate(dayOfMonth: 1, monthNeptu: 210,
      centuryNeptu: 0, yearNeptu: 0).pawukonIndex, 1);
  });
}
