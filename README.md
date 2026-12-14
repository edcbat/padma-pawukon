# PADMA PAWUKON 0.4.0

Offline-first Pawukon and weton app with Javanese heritage styling.

## PADMA Motion & Expression
- Android front-camera pose detection using ML Kit.
- Detects 33 pose landmarks through ML Kit Pose Detection.
- Heuristic visible gestures: left/right/both arms raised and arms open.
- Movement level from normalized landmark displacement between consecutive camera frames.
- Visible face cues: smile probability and eye-open probability.
- Camera starts only after user action and Android permission; audio is disabled.
- App stops the camera when the screen is left or the app is backgrounded.
- No frames, photos, video, face templates or biometric identifiers are saved or uploaded.

The feature does not identify people and does not determine true emotions or psychological state. It reports visible cues only. A smile probability is not proof that someone is happy. Pose detection is a beta ML Kit feature and accuracy varies with device, lighting, distance and framing.

## Android build
- Flutter 3.24.5 / Dart-compatible package versions.
- Android minSdk 23, compileSdk 35, Java 11 for selected ML Kit packages.
- ARM64 release APK via GitHub Actions.

## Pawukon
The calendar engine uses the stated BMKG Almanak 2025 anchor: 7 December 2025 = Minggu Pon, Wuku 14 Mandasia. Naas/Wangkès remains an attributed regional method, not a universal pakem.
