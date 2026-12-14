# PADMA PAWUKON 0.6.0

Offline-first Pawukon and weton app with Javanese heritage styling.

## PADMA EVP LAB
- Dedicated screen for accelerometer, gyroscope and magnetometer telemetry.
- Sensor sessions are user-started and user-stopped; samples are timestamped and exported as CSV.
- Manual MARK button adds a timestamp to the session log.
- Optional microphone recording starts only after an explicit user action and Android permission. A native Android AudioRecord bridge writes PCM WAV files; it does not use the FM tuner.
- EVP recordings use WAV PCM 16-bit, mono 44.1 kHz through Android AudioRecord. PADMA does not add synthetic noise; device-level microphone processing may still apply.
- Audio and CSV stay in app-private storage until the user shares them through Android's share sheet.
- PADMA can attempt to open Samsung's stock FM Radio app. Direct frequency tuning, rapid FM sweep, and FM audio capture are not implemented.
- S Pen Air Actions are not integrated yet.

## PADMA Motion, Skeleton & White Noise
- Android camera selection supports front and rear cameras when both are exposed by the device.
- ML Kit face detection draws a face bounding box; pose detection draws a stick-figure skeleton using visible body joints.
- Heuristic visible gestures: left/right/both arms raised and arms open.
- Movement level comes from normalized landmark displacement between analyzed frames.
- Face output is limited to model probabilities for smile-like pattern and eye openness; these are not emotion or mood readings.
- White noise is generated offline in the app and played only after a user presses Play. It does not capture microphone input or detect speech.
- Camera starts only after user action and Android permission; camera audio capture is disabled.
- Camera and white noise stop when the app is backgrounded; white noise does not auto-resume.
- No camera frames, photos, video, face templates or biometric identifiers are saved or uploaded.

The app does not identify people, infer intent, or determine psychological state. White noise and EVP recordings cannot verify communication with any person or entity; perceived speech-like patterns can occur through ordinary auditory perception. Sensor changes are measurements of the local physical environment, not evidence of paranormal activity.

## Samsung Galaxy Note10 Lite
The SM-N770F user manual describes the built-in FM Radio app and says wired earphones serve as the FM antenna. PADMA can open the stock Radio app when its package is detected, but direct tuner control requires a supported Samsung FM SDK integration and has not been enabled. PADMA therefore does not display fabricated scan frequencies.

The EVP recorder uses the microphone, not the FM tuner. It does not ingest audio from Samsung's Radio app.

## Android build
- Flutter 3.24.5 / Dart-compatible package versions.
- Android minSdk 23, compileSdk 35, Java 17 for selected ML Kit packages.
- ARM64 release APK via GitHub Actions.
- CI runs `flutter pub get`, `flutter analyze --no-fatal-infos`, `flutter test`, and an optimized ARM64 release build.

## Pawukon
The calendar engine uses the stated BMKG Almanak 2025 anchor: 7 December 2025 = Minggu Pon, Wuku 14 Mandasia. Naas/Wangkès remains an attributed regional method, not a universal pakem.
