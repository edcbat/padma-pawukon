import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/services/evp_session_log.dart';

void main() {
  group('EvpSessionLog', () {
    test('stores a sensor sample and timestamp', () {
      final log = EvpSessionLog();
      final stamp = DateTime.utc(2026, 12, 15, 10, 20, 30);
      log.addMeasurement(
        'MAGNETOMETER',
        x: 12.3456,
        y: -4.2,
        z: 38.0,
        timestamp: stamp,
      );
      expect(log.length, 1);
      expect(log.entries.single.timestamp, stamp);
      expect(log.entries.single.kind, 'MAGNETOMETER');
      expect(log.entries.single.x, 12.3456);
    });

    test('quotes CSV bookmark text safely', () {
      final log = EvpSessionLog();
      log.addMarker('MARK "A"', timestamp: DateTime.utc(2026, 12, 15));
      expect(log.toCsv(), contains('timestamp,kind,x,y,z,note'));
      expect(log.toCsv(), contains('"MARK ""A"""'));
    });

    test('clear resets the current session log', () {
      final log = EvpSessionLog();
      log.addMarker('Mulai');
      log.clear();
      expect(log.length, 0);
      expect(log.toCsv().trim(), 'timestamp,kind,x,y,z,note');
    });
  });
}
