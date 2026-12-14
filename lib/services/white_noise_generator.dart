import 'dart:math';

import 'dart:typed_data';

/// Creates a short, mono PCM WAV containing locally-generated white noise.
/// No microphone, network or user audio is used.
class WhiteNoiseGenerator {
  WhiteNoiseGenerator._();

  static Uint8List createWav({
    int sampleRate = 22050,
    int durationSeconds = 3,
    int? seed,
  }) {
    if (sampleRate < 8000 || sampleRate > 48000) {
      throw ArgumentError.value(sampleRate, 'sampleRate');
    }
    if (durationSeconds < 1 || durationSeconds > 10) {
      throw ArgumentError.value(durationSeconds, 'durationSeconds');
    }

    const bytesPerSample = 2;
    final sampleCount = sampleRate * durationSeconds;
    final dataLength = sampleCount * bytesPerSample;
    final bytes = Uint8List(44 + dataLength);
    final header = ByteData.sublistView(bytes);

    header.setUint32(0, 0x52494646, Endian.big); // RIFF
    header.setUint32(4, 36 + dataLength, Endian.little);
    header.setUint32(8, 0x57415645, Endian.big); // WAVE
    header.setUint32(12, 0x666d7420, Endian.big); // fmt 
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little); // PCM
    header.setUint16(22, 1, Endian.little); // mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * bytesPerSample, Endian.little);
    header.setUint16(32, bytesPerSample, Endian.little);
    header.setUint16(34, 16, Endian.little);
    header.setUint32(36, 0x64617461, Endian.big); // data
    header.setUint32(40, dataLength, Endian.little);

    final random = Random(seed);
    final fadeSamples =
        (sampleRate * 0.008).round().clamp(1, sampleCount ~/ 2);
    for (var i = 0; i < sampleCount; i++) {
      final fadeIn = (i + 1) / fadeSamples;
      final fadeOut = (sampleCount - i) / fadeSamples;
      final envelope = min(1.0, min(fadeIn, fadeOut));
      // Conservative PCM amplitude; the player volume starts at 8%.
      final sample = ((random.nextDouble() * 2 - 1) * 12000 * envelope)
          .round()
          .clamp(-32768, 32767)
          .toInt();
      header.setInt16(44 + i * bytesPerSample, sample, Endian.little);
    }
    return bytes;
  }
}
