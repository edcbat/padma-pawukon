#!/usr/bin/env python3
"""Set Android minSdk to API 26 for the bundled LiteRT native runtime."""
from pathlib import Path

candidates = [
    Path("android/app/build.gradle"),
    Path("android/app/build.gradle.kts"),
]
for path in candidates:
    if not path.exists():
        continue
    text = path.read_text()
    text = text.replace(
        "minSdkVersion flutter.minSdkVersion", "minSdkVersion 26"
    ).replace(
        "minSdk = flutter.minSdkVersion", "minSdk = 26"
    )
    path.write_text(text)
    if "minSdkVersion 26" not in text and "minSdk = 26" not in text:
        raise RuntimeError(f"Could not set minSdk 26 in {path}")
    print(f"Android minimum SDK set to 26 in {path}")
    break
else:
    raise RuntimeError("Generated Android app Gradle file was not found.")
