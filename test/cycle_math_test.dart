import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/services/cycle_math.dart';

void main() {
  test('index normalizes into 1..210', () {
    expect(CycleMath.normalizePawukonIndex(381), 171);
    expect(CycleMath.normalizePawukonIndex(210), 210);
    expect(CycleMath.normalizePawukonIndex(211), 1);
    expect(CycleMath.normalizePawukonIndex(421), 1);
  });
  test('wuku grouping is seven consecutive positions', () {
    expect(CycleMath.wukuNumberFromIndex(1), 1);
    expect(CycleMath.wukuNumberFromIndex(7), 1);
    expect(CycleMath.wukuNumberFromIndex(8), 2);
    expect(CycleMath.wukuNumberFromIndex(171), 25);
    expect(CycleMath.dayWithinWuku(171), 3);
  });
  test('advance wraps after 210 days', () {
    expect(CycleMath.advanceIndex(171, 210), 171);
    expect(CycleMath.advanceIndex(210, 1), 1);
  });
}
