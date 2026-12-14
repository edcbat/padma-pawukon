import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/services/white_noise_generator.dart';

void main() {
  test('creates a valid PCM WAV with requested duration and sample rate', () {
    final wav = WhiteNoiseGenerator.createWav(
      sampleRate: 16000,
      durationSeconds: 2,
      seed: 7,
    );
    expect(wav, isA<Uint8List>());
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(String.fromCharCodes(wav.sublist(12, 16)), 'fmt ');
    expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');
    final header = ByteData.sublistView(wav);
    expect(header.getUint16(20, Endian.little), 1);
    expect(header.getUint16(22, Endian.little), 1);
    expect(header.getUint32(24, Endian.little), 16000);
    expect(header.getUint32(40, Endian.little), 64000);
    expect(wav.length, 64044);
  });

  test('rejects unreasonable sample rates and durations', () {
    expect(() => WhiteNoiseGenerator.createWav(sampleRate: 1000),
        throwsArgumentError);
    expect(() => WhiteNoiseGenerator.createWav(durationSeconds: 30),
        throwsArgumentError);
  });

  test('seeded white noise is reproducible and not silent', () {
    final first = WhiteNoiseGenerator.createWav(seed: 42);
    final second = WhiteNoiseGenerator.createWav(seed: 42);
    expect(first, orderedEquals(second));
    expect(first.skip(44).any((byte) => byte != 0), isTrue);
  });
}
