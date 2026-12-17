#!/usr/bin/env python3
"""Add a regional Maven Central mirror to Flutter's bundled Gradle build.

The Flutter Gradle plugin is an included build. Repositories declared only in
the app's android/settings.gradle do not control this included build, so patch
the SDK scripts in the ephemeral CI checkout before Gradle starts.
"""
from pathlib import Path
import os

root_value = os.environ.get("FLUTTER_ROOT")
if not root_value:
    raise RuntimeError("FLUTTER_ROOT is not set by subosito/flutter-action.")

root = Path(root_value)
mirror_line = 'maven { url = uri("https://maven-central-asia.storage-download.googleapis.com/maven2/") }'
files = [
    root / "packages/flutter_tools/gradle/settings.gradle.kts",
    root / "packages/flutter_tools/gradle/src/main/groovy/flutter.groovy",
    root / "packages/flutter_tools/gradle/src/main/kotlin/dependency_version_checker.gradle.kts",
]

patched = 0
for path in files:
    if not path.exists():
        continue
    content = path.read_text()
    if mirror_line in content:
        continue

    if path.name == "settings.gradle.kts":
        anchor = "    repositories {\n"
        insertion = "    repositories {\n        " + mirror_line + "\n"
    else:
        anchor = "    repositories {\n"
        insertion = "    repositories {\n        " + mirror_line + "\n"

    if anchor not in content:
        raise RuntimeError(f"Could not find repositories block in {path}")
    path.write_text(content.replace(anchor, insertion, 1))
    patched += 1
    print(f"Added Asia-Pacific Maven Central mirror to {path}")

if patched == 0 and not all(
    path.exists() and mirror_line in path.read_text() for path in files[:1]
):
    raise RuntimeError("No Flutter Gradle repository files were patched.")

print(f"Flutter Gradle Maven mirror configured ({patched} files changed).")
