#!/usr/bin/env python3
"""Install the native offline Spirit Box engine and microphone recorder."""
from pathlib import Path
import re

PACKAGE_DIR = Path("android/app/src/main/kotlin/id/padmaproject/padma_pawukon")
NATIVE_DIR = Path("native/android")
PACKAGE_DIR.mkdir(parents=True, exist_ok=True)

for name in ("MainActivity.kt", "SpiritBoxAudioEngine.kt"):
    source = NATIVE_DIR / name
    if not source.is_file():
        raise RuntimeError(f"Required native source is missing: {source}")
    (PACKAGE_DIR / name).write_text(source.read_text(encoding="utf-8"), encoding="utf-8")

manifest = Path("android/app/src/main/AndroidManifest.xml")
if not manifest.is_file():
    raise RuntimeError("Generated AndroidManifest.xml was not found.")

text = manifest.read_text(encoding="utf-8")
permission = '<uses-permission android:name="android.permission.RECORD_AUDIO" />'
if permission not in text:
    match = re.search(r"<manifest[^>]*>", text)
    if not match:
        raise RuntimeError("Could not locate manifest root.")
    text = text[:match.end()] + "\n    " + permission + text[match.end():]

# The Spirit Box is a local audio-bank player; it has no tuner or FM package
# integration. Remove any stale package visibility declarations from older builds.
text = re.sub(
    r"\s*<queries>\s*<package android:name=\"com\.sec\.android\.app\.fm\"\s*/>\s*</queries>\s*",
    "\n",
    text,
    flags=re.DOTALL,
)
manifest.write_text(text, encoding="utf-8")
print("Installed MainActivity and offline SpiritBoxAudioEngine; added RECORD_AUDIO permission.")
