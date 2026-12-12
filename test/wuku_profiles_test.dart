import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/data/wuku_profiles.dart';

void main() {
  test('source profiles are tied to example weton and Wuku, not generalised', () {
    expect(profilesForWuku(1).length, 2);
    expect(profilesForWuku(3).length, 2);
    expect(profilesForWuku(21).length, 2);
    expect(profilesForWuku(6).single.exampleWeton, 'Kamis Paing');
    expect(profilesForWuku(14).single.sourceWukuName, 'Mandhasiya');
  });

  test('six standard Wuku names have no mapped entry in this selected source chapter', () {
    for (final number in [5, 7, 16, 19, 25, 27]) {
      expect(profilesForWuku(number), isEmpty);
    }
  });
}
