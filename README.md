# PADMA PAWUKON

A Flutter starter project for an offline-first Javanese Pawukon research application.

## Included in this repository
- Flutter application shell and Android build workflow.
- 30-wuku reference list.
- Saptawara and Pancawara neptu reference values.
- Configurable research-formula calculator.
- 210-day cycle arithmetic helpers.
- Local SQLite schema for calculation history, source registry, and future verified tables.
- Unit tests for cycle arithmetic and research-formula normalization.

## Build Android APK from a phone
1. Open the **Actions** tab.
2. Choose **Build Android APK**.
3. Press **Run workflow** on branch `main`.
4. When the run completes, open its summary and download artifact `padma-pawukon-debug-apk`.
5. Extract the artifact ZIP and install the APK on Android.

The workflow runs `flutter pub get`, `flutter analyze`, `flutter test`, and `flutter build apk --debug`.

## Important research status
This is a starter scaffold, not a production-validated Pawukon calendar. The full 210-position table, source-backed month/century/year neptu values, historical anchor, and Javanese-to-Gregorian date conversion rules still require primary-source verification. The configurable formula is represented as a research method, not a universally authoritative pakem.

See [docs/RESEARCH_STATUS.md](docs/RESEARCH_STATUS.md) for the validation checklist.


Latest CI fix: Android generation uses the Dart package name `padma_pawukon` while the GitHub repository remains `padma-pawukon`.

The sample widget test is customized for `PadmaPawukonApp`.

CI build configuration now pins Java 17 for Gradle compatibility.
