# PADMA PAWUKON 0.5.0

Offline-first Pawukon and weton app with Javanese heritage styling.

## PADMA Motion, Skeleton & White Noise
- Android camera selection supports front and rear cameras when both are exposed by the device.
- ML Kit face detection draws a face bounding box; pose detection draws a stick-figure skeleton using visible body joints.
- Heuristic visible gestures: left/right/both arms raised and arms open.
- Movement level comes from normalized landmark displacement between analyzed frames.
- Face output is limited to model probabilities for smile-like pattern and eye openness; these are not emotion or mood readings.
- White noise is generated offline in the app and played only after a user presses Play. It does not capture microphone input or detect speech.
- Camera starts only after user action and Android permission; camera audio capture is disabled.
- Camera and white noise stop when the app is backgrounded; white noise does not auto-resume.
- No frames, photos, video, microphone recordings, face templates or biometric identifiers are saved or uploaded.

The feature does not identify people, infer intent, or determine psychological state. A smile probability is not proof that someone is happy. White noise cannot verify or establish communication with any person or entity; perceived speech-like patterns can occur through ordinary auditory perception. Pose detection is a beta ML Kit feature; accuracy varies with device, lighting, distance, framing and occlusion.

## Android build
- Flutter 3.24.5 / Dart-compatible package versions.
- Android minSdk 23, compileSdk 35, Java 11 for selected ML Kit packages.
- ARM64 release APK via GitHub Actions.

## Pawukon
The calendar engine uses the stated BMKG Almanak 2025 anchor: 7 December 2025 = Minggu Pon, Wuku 14 Mandasia. Naas/Wangkès remains an attributed regional method, not a universal pakem.
