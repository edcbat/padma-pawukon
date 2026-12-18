#!/usr/bin/env python3
"""Pin AndroidX WorkManager and preserve Room's reflective database implementation."""
from pathlib import Path
import re

candidates = [Path("android/app/build.gradle.kts"), Path("android/app/build.gradle")]
app = next((p for p in candidates if p.exists()), None)
if app is None:
    raise SystemExit("Android app Gradle file not found")

text = app.read_text(encoding="utf-8")
dependency = 'implementation("androidx.work:work-runtime:2.11.2")'
if "androidx.work:work-runtime" not in text:
    # Flutter's generated Kotlin DSL app module may not contain a dependencies block.
    # Appending a standard block is valid in both supported Gradle DSL variants.
    text += "\n\ndependencies {\n    " + dependency + "\n}\n"

rules = Path("android/app/proguard-rules.pro")
rules.write_text("""# WorkManager creates its Room database implementation reflectively.
-keep class androidx.work.impl.WorkDatabase { *; }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class androidx.work.** { *; }
""", encoding="utf-8")

# Ensure the release variant consumes the keep rules, regardless of signing config.
if "proguard-rules.pro" not in text:
    match = re.search(r"(?s)buildTypes\\s*\\{\\s*release\\s*\\{", text)
    if match:
        insertion = match.end()
        if app.suffix == ".kts":
            keep = '\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")'
        else:
            keep = "\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'"
        text = text[:insertion] + keep + text[insertion:]

app.write_text(text, encoding="utf-8")
print(f"Configured WorkManager 2.11.2 and Room keep rules in {app}")
