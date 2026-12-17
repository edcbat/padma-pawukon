#!/usr/bin/env python3
"""Configure Android SDK and compatible Gradle/Kotlin versions for LiteRT."""
from pathlib import Path
import re

MIN_SDK = 26
COMPILE_SDK = 36
AGP_VERSION = "9.3.1"
KOTLIN_VERSION = "2.4.20"
GRADLE_VERSION = "9.5.0"

# Flutter 3.50 requires AGP >=9.1.1, Gradle >=9.3.1 and KGP >=2.4.10.
# Use the Flutter 3.50 template defaults to avoid unsupported build toolchains.
settings_candidates = [
    Path("android/settings.gradle"),
    Path("android/settings.gradle.kts"),
]
settings_path = next((p for p in settings_candidates if p.exists()), None)
if settings_path is None:
    raise RuntimeError("Generated Android settings.gradle was not found.")

settings = settings_path.read_text()
settings, agp_count = re.subn(
    r'(id\s*\(?\s*["\']com\.android\.application["\']\)?\s+version\s+["\'])[^"\']+(["\']\s+apply\s+false)',
    rf'\g<1>{AGP_VERSION}\2',
    settings,
    count=1,
)
settings, kotlin_count = re.subn(
    r'(id\s*\(?\s*["\']org\.jetbrains\.kotlin\.android["\']\)?\s+version\s+["\'])[^"\']+(["\']\s+apply\s+false)',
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
    "compileSdkVersion flutter.compileSdkVersion", f"compileSdkVersion {COMPILE_SDK}"
).replace(
    "compileSdk = flutter.compileSdkVersion", f"compileSdk = {COMPILE_SDK}"
).replace(
    "minSdkVersion flutter.minSdkVersion", f"minSdkVersion {MIN_SDK}"
).replace(
    "minSdk = flutter.minSdkVersion", f"minSdk = {MIN_SDK}"
)
if "minSdkVersion 26" not in app_text and "minSdk = 26" not in app_text:
    raise RuntimeError(f"Could not set minSdk 26 in {app_path}")
app_path.write_text(app_text)
print(f"Android compile SDK set to {COMPILE_SDK}; minimum SDK set to {MIN_SDK} in {app_path}")
