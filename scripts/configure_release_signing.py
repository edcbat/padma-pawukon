#!/usr/bin/env python3
"""Prepare a temporary Android release signing config from GitHub Actions secrets."""
from __future__ import annotations
import base64
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ANDROID_APP = ROOT / "android" / "app"
GRADLE_FILE = ANDROID_APP / "build.gradle"
KEYSTORE_FILE = ANDROID_APP / "upload-keystore.jks"

required = (
    "ANDROID_KEYSTORE_BASE64",
    "ANDROID_KEYSTORE_PASSWORD",
    "ANDROID_KEY_ALIAS",
    "ANDROID_KEY_PASSWORD",
)
missing = [name for name in required if not os.environ.get(name)]
if missing:
    raise SystemExit("Missing GitHub Actions secrets: " + ", ".join(missing))

try:
    keystore_bytes = base64.b64decode(
        os.environ["ANDROID_KEYSTORE_BASE64"], validate=True
    )
except Exception as exc:
    raise SystemExit("ANDROID_KEYSTORE_BASE64 is not valid Base64.") from exc

if len(keystore_bytes) < 1024:
    raise SystemExit("Decoded release keystore is unexpectedly small.")

ANDROID_APP.mkdir(parents=True, exist_ok=True)
KEYSTORE_FILE.write_bytes(keystore_bytes)

if not GRADLE_FILE.exists():
    raise SystemExit("Generated android/app/build.gradle was not found.")

gradle = GRADLE_FILE.read_text(encoding="utf-8")
if "signingConfigs {" in gradle and "signingConfigs.release" in gradle:
    raise SystemExit("Release signing configuration already exists; refusing duplicate insertion.")

android_open = re.search(r"(?m)^android\s*\{\s*$", gradle)
if not android_open:
    raise SystemExit("Could not find the Android Gradle configuration block.")

signing_block = '''android {
    signingConfigs {
        release {
            keyAlias = System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
            storeFile = file("upload-keystore.jks")
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
        }
    }
'''
gradle = gradle[:android_open.start()] + signing_block + gradle[android_open.end():]

pattern = re.compile(
    r"(?m)^(?P<indent>\s*)signingConfig\s*=\s*signingConfigs\.debug\s*$"
)
gradle, count = pattern.subn(
    lambda match: f'{match.group("indent")}signingConfig = signingConfigs.release',
    gradle,
    count=1,
)
if count != 1:
    KEYSTORE_FILE.unlink(missing_ok=True)
    raise SystemExit("Could not safely replace Flutter's default debug signing config.")

GRADLE_FILE.write_text(gradle, encoding="utf-8")
print("Release signing configured. Private values were not printed.")
