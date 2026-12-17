#!/usr/bin/env python3
"""Configure Android SDK and compatible Gradle/Kotlin versions for LiteRT."""
from pathlib import Path
import re

MIN_SDK = 26
AGP_VERSION = "8.4.0"
KOTLIN_VERSION = "2.2.20"
GRADLE_VERSION = "8.7"

# Flutter 3.24.5 templates use AGP 8.1.0, Kotlin 1.8.22, and Gradle 8.3.
# LiteRT's Android plugin uses Kotlin 2.2 metadata; upgrade to a compatible set.
settings_candidates = [
    Path("android/settings.gradle"),
    Path("android/settings.gradle.kts"),
]
settings_path = next((p for p in settings_candidates if p.exists()), None)
if settings_path is None:
    raise RuntimeError("Generated Android settings.gradle was not found.")

settings = settings_path.read_text()
settings, agp_count = re.subn(
    r'(id\s+["\']com\.android\.application["\']\s+version\s+["\'])[^"\']+(["\']\s+apply\s+false)',
    rf'\g<1>{AGP_VERSION}\2',
    settings,
    count=1,
)
settings, kotlin_count = re.subn(
    r'(id\s+["\']org\.jetbrains\.kotlin\.android["\']\s+version\s+["\'])[^"\']+(["\']\s+apply\s+false)',
    rf'\g<1>{KOTLIN_VERSION}\2',
    settings,
    count=1,
)
if agp_count != 1 or kotlin_count != 1:
    raise RuntimeError(
        "Could not update Android plugin versions in settings.gradle "
        f"(AGP matches={agp_count}, Kotlin matches={kotlin_count})."
    )
settings_path.write_text(settings)
print(f"Android Gradle Plugin set to {AGP_VERSION}")
print(f"Kotlin Gradle Plugin set to {KOTLIN_VERSION}")

wrapper = Path("android/gradle/wrapper/gradle-wrapper.properties")
if not wrapper.exists():
    raise RuntimeError("Gradle wrapper properties file was not found.")
wrapper_text = wrapper.read_text()
wrapper_text, wrapper_count = re.subn(
    r"(distributionUrl=.*?/gradle-)\d+(?:\.\d+){1,2}(-all\.zip)",
    rf"\g<1>{GRADLE_VERSION}\2",
    wrapper_text,
    count=1,
)
if wrapper_count != 1:
    raise RuntimeError("Could not update the Gradle wrapper version.")
wrapper.write_text(wrapper_text)
print(f"Gradle wrapper set to {GRADLE_VERSION}")

app_candidates = [
    Path("android/app/build.gradle"),
    Path("android/app/build.gradle.kts"),
]
app_path = next((p for p in app_candidates if p.exists()), None)
if app_path is None:
    raise RuntimeError("Generated Android app Gradle file was not found.")

app_text = app_path.read_text()
app_text = app_text.replace(
    "minSdkVersion flutter.minSdkVersion", f"minSdkVersion {MIN_SDK}"
).replace(
    "minSdk = flutter.minSdkVersion", f"minSdk = {MIN_SDK}"
)
if "minSdkVersion 26" not in app_text and "minSdk = 26" not in app_text:
    raise RuntimeError(f"Could not set minSdk 26 in {app_path}")
app_path.write_text(app_text)
print(f"Android minimum SDK set to {MIN_SDK} in {app_path}")
