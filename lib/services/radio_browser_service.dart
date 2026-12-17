import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A public internet-radio stream record. The URL is deliberately restricted
/// to HTTPS in this release so the scanner does not silently enable cleartext
/// traffic for arbitrary stations.
class RadioStation {
  const RadioStation({
    required this.uuid,
    required this.name,
    required this.streamUrl,
    this.country = '',
    this.language = '',
    this.codec = '',
    this.bitrate = 0,
  });

  final String uuid;
  final String name;
  final String streamUrl;
  final String country;
  final String language;
  final String codec;
  final int bitrate;

  factory RadioStation.fromJson(Map<String, dynamic> json) {
    final uuid = (json['stationuuid'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final url = (json['url_resolved'] ?? json['url'] ?? '').toString().trim();
    final uri = Uri.tryParse(url);
    if (uuid.isEmpty || name.isEmpty || uri == null ||
        uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty) {
      throw const FormatException('Station does not have a valid HTTPS stream.');
    }
    return RadioStation(
      uuid: uuid,
      name: name,
      streamUrl: uri.toString(),
      country: (json['country'] ?? '').toString().trim(),
      language: (json['language'] ?? '').toString().trim(),
      codec: (json['codec'] ?? '').toString().trim(),
      bitrate: int.tryParse((json['bitrate'] ?? '').toString()) ?? 0,
    );
  }

  String get description {
    final parts = <String>[
      if (country.isNotEmpty) country,
      if (codec.isNotEmpty) codec.toUpperCase(),
      if (bitrate > 0) '${bitrate} kbps',
    ];
    return parts.isEmpty ? 'Internet radio stream' : parts.join(' • ');
  }
}

/// Radio Browser API client. The catalogue is community-maintained and may
/// contain offline or changing URLs; every stream is checked again at playback.
class RadioBrowserService {
  static const List<String> _hosts = <String>[
    'de1.api.radio-browser.info',
    'at1.api.radio-browser.info',
    'nl1.api.radio-browser.info',
  ];

  Future<List<RadioStation>> searchStations({int limit = 60}) async {
    Object? lastError;
    for (final host in _hosts) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      try {
        final uri = Uri.https(host, '/json/stations/search', <String, String>{
          'limit': limit.clamp(10, 100).toString(),
          'hidebroken': 'true',
          'lastcheckok': '1',
          'order': 'random',
          'reverse': 'false',
          'is_https': 'true',
        });
        final request = await client.getUrl(uri).timeout(
          const Duration(seconds: 12),
        );
        request.headers.set(HttpHeaders.userAgentHeader, 'PADMA-PAWUKON/0.8.0 (Android)');
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        final response = await request.close().timeout(
          const Duration(seconds: 15),
        );
        if (response.statusCode != HttpStatus.ok) {
          throw HttpException('Radio catalogue HTTP ${response.statusCode}', uri: uri);
        }
        final body = await utf8.decoder.bind(response).join().timeout(
          const Duration(seconds: 15),
        );
        final decoded = jsonDecode(body);
        if (decoded is! List) {
          throw const FormatException('Radio catalogue returned an unexpected response.');
        }
        final stations = <RadioStation>[];
        final seen = <String>{};
        for (final value in decoded) {
          if (value is! Map) continue;
          try {
            final station = RadioStation.fromJson(
              Map<String, dynamic>.from(value),
            );
            if (seen.add(station.uuid)) stations.add(station);
          } on FormatException {
            // Skip entries without a usable HTTPS stream.
          }
        }
        if (stations.length >= 3) return stations;
        lastError = StateError('Fewer than three playable HTTPS stations were returned.');
      } catch (error) {
        lastError = error;
      } finally {
        client.close(force: true);
      }
    }
    throw StateError('Tidak dapat memuat stasiun internet radio: $lastError');
  }

  /// Uses the Radio Browser click-counter endpoint before playback, as
  /// requested by the directory API. Falls back to its resolved URL.
  Future<String> resolveAndCount(RadioStation station) async {
    for (final host in _hosts) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      try {
        final uri = Uri.https(host, '/json/url/${station.uuid}');
        final request = await client.getUrl(uri).timeout(
          const Duration(seconds: 8),
        );
        request.headers.set(HttpHeaders.userAgentHeader, 'PADMA-PAWUKON/0.8.0 (Android)');
        final response = await request.close().timeout(
          const Duration(seconds: 10),
        );
        if (response.statusCode != HttpStatus.ok) continue;
        final body = await utf8.decoder.bind(response).join().timeout(
          const Duration(seconds: 8),
        );
        final decoded = jsonDecode(body);
        if (decoded is Map) {
          final url = (decoded['url'] ?? '').toString().trim();
          final resolved = Uri.tryParse(url);
          if (resolved != null &&
              resolved.scheme.toLowerCase() == 'https' &&
              resolved.host.isNotEmpty) {
            return resolved.toString();
          }
        }
      } catch (_) {
        // Try the next directory mirror.
      } finally {
        client.close(force: true);
      }
    }
    return station.streamUrl;
  }
}
