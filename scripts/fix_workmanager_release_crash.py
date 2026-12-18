#!/usr/bin/env python3
"""Work around AndroidX WorkManager/Room reflective construction in release APKs."""
from pathlib import Path

candidates = [Path("android/app/build.gradle.kts"), Path("android/app/build.gradle")]
app = next((p for p in candidates if p.exists()), None)
if app is None:
    raise SystemExit("Android app Gradle file not found")

text = app.read_text(encoding="utf-8")
dependency = 'implementation("androidx.work:work-runtime:2.11.2")'
if "androidx.work:work-runtime" not in text:
    marker = "dependencies {"
    if marker not in text:
        raise SystemExit("Could not find dependencies block in Android app Gradle file")
    text = text.replace(marker, marker + "\n    " + dependency, 1)

rules = Path("android/app/proguard-rules.pro")
rules.write_text("""# WorkManager creates its Room database implementation reflectively.
-keep class androidx.work.impl.WorkDatabase { *; }
-keep class androidx.work.impl.WorkDatabase_Impl { <init>(); }
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.** { *; }
""", encoding="utf-8")

if "proguard-rules.pro" not in text:
    marker = "release {"
    index = text.find(marker)
    if index >= 0:
        insert_at = index + len(marker)
        if app.suffix == ".kts":
            line = '\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")'
        else:
            line = "\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'"
        text = text[:insert_at] + line + text[insert_at:]

app.write_text(text, encoding="utf-8")
print(f"Configured WorkManager 2.11.2 and Room/WorkManager keep rules in {app}")
