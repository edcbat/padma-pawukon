#!/usr/bin/env python3
"""Generate deterministic, synthetic, non-speech audio textures for offline engine QA."""
from pathlib import Path
import math
import random
import struct
import wave

ROOT = Path("assets/audio_bank")
RATE = 44100
DURATION_SECONDS = 3.0
ROOT.mkdir(parents=True, exist_ok=True)

# These are deliberately synthetic timbral/noise textures, not human speech,
# recordings of people, EVP evidence, or samples copied from third parties.
profiles = [
    ("test_texture_low.wav", (135.0, 260.0, 410.0), 0.010),
    ("test_texture_mid.wav", (190.0, 520.0, 930.0), 0.015),
    ("test_texture_high.wav", (310.0, 740.0, 1480.0), 0.012),
    ("test_texture_noise.wav", (220.0, 580.0, 1250.0), 0.018),
]

for name, frequencies, amplitude in profiles:
    rng = random.Random(name)
    count = int(RATE * DURATION_SECONDS)
    output = bytearray()
    phases = [rng.random() * math.tau for _ in frequencies]
    for i in range(count):
        t = i / RATE
        slow = 0.72 + 0.20 * math.sin(math.tau * (0.17 + 0.015 * frequencies[0] / 1000) * t)
        tone = 0.0
        for index, frequency in enumerate(frequencies):
            drift = 1.0 + 0.012 * math.sin(math.tau * (0.07 + index * 0.025) * t + phases[index])
            tone += math.sin(math.tau * frequency * drift * t + phases[index]) / (index + 1)
        noise = rng.uniform(-1.0, 1.0) * (0.08 if "noise" in name else 0.015)
        # Smooth 20 ms entry/exit to avoid hard edges in test clips.
        fade = min(1.0, t / 0.02, (DURATION_SECONDS - t) / 0.02)
        sample = max(-0.98, min(0.98, (tone / 2.0 + noise) * slow * amplitude * fade))
        output.extend(struct.pack("<h", int(sample * 32767)))

    target = ROOT / name
    with wave.open(str(target), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(output)
    print(f"Generated {target} ({count} samples, PCM16 mono, {RATE} Hz)")

(ROOT / "README.txt").write_text(
    "PADMA Spirit Box test bank\n"
    "These four files are locally generated synthetic, non-speech audio textures.\n"
    "They exist only to validate offline playback, sweep scheduling and DSP.\n"
    "They are not human voices, EVP evidence, radio recordings or paranormal data.\n"
    "Additional WAV/OGG files may be added here when rights and provenance are known.\n",
    encoding="utf-8",
)
