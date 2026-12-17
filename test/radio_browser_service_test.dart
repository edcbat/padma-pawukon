import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/services/radio_browser_service.dart';

void main() {
  group('RadioStation validation', () {
    test('accepts a station with a usable HTTPS stream', () {
      final station = RadioStation.fromJson({
        'stationuuid': 'station-1',
        'name': 'PADMA Test Radio',
        'url_resolved': 'https://radio.example/live.mp3',
        'country': 'Indonesia',
        'codec': 'MP3',
        'bitrate': 128,
      });

      expect(station.uuid, 'station-1');
      expect(station.name, 'PADMA Test Radio');
      expect(station.streamUrl, 'https://radio.example/live.mp3');
      expect(station.description, contains('Indonesia'));
      expect(station.description, contains('128 kbps'));
    });

    test('rejects a plain HTTP stream', () {
      expect(
        () => RadioStation.fromJson({
          'stationuuid': 'station-2',
          'name': 'Insecure Radio',
          'url_resolved': 'http://radio.example/live.mp3',
        }),
        throwsFormatException,
      );
    });

    test('rejects incomplete directory rows', () {
      expect(
        () => RadioStation.fromJson({
          'stationuuid': '',
          'name': 'Missing identifier',
          'url_resolved': 'https://radio.example/live.mp3',
        }),
        throwsFormatException,
      );
    });
  });
}
