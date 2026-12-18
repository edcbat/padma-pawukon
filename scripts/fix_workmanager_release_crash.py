#!/usr/bin/env python3
"""Work around AndroidX WorkManager/Room reflective construction in release APKs."""
from pathlib import Path
import re

candidates = [Path("android/app/build.gradle.kts"), Path("android/app/build.gradle")]
app = next((p for p in candidates if p.exists()), None)
if app is None:
    raise SystemExit("Android app Gradle file not found")

text = app.read_text(encoding="utf-8")
dependency = 'implementation("androidx.work:work-runtime:2.11.2")'
if "androidx.work:work-runtime" not in text:
    match = re.search(r"(?m)^dependencies\\s*\\{", text)
    if not match:
        raise SystemExit("Could not find dependencies block in Android app Gradle file")
    insert_at = match.end()
    text = text[:insert_at] + "\\n    " + dependency + text[insert_at:]
    app.write_text(text, encoding="utf-8")

rules = Path("android/app/proguard-rules.pro")
rules.write_text("""# WorkManager creates its Room database implementation reflectively.
# Keep the generated implementation and its no-argument constructor in release builds.
-keep class androidx.work.impl.WorkDatabase { *; }
-keep class androidx.work.impl.WorkDatabase_Impl { <init>(); }
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.** { *; }
""", encoding="utf-8")

# Ensure the release build consumes the explicit keep rules.
text = app.read_text(encoding="utf-8")
if "proguard-rules.pro" not in text:
    if app.suffix == ".kts":
        pattern = r"(?s)(buildTypes\\s*\\{\\s*release\\s*\\{)"
        replacement = r'\\1\\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")'
    else:
        pattern = r"(?s)(buildTypes\\s*\\{\\s*release\\s*\\{)"
        replacement = r"""\\1
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'"""
    updated, count = re.subn(pattern, replacement, text, count=1)
    if count:
        app.write_text(updated, encoding="utf-8")
    else:
        print("No explicit release buildTypes block; WorkManager version override is still applied.")

print(f"Configured WorkManager 2.11.2 and Room/WorkManager keep rules in {app}")
