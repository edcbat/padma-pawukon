# PADMA PAWUKON 0.4.0

Offline-first Pawukon and weton app with Javanese heritage styling.

## New: PADMA Motion & Expression
- Front-camera body pose detection using ML Kit Pose Detection.
- Visible gestures: left/right arm raised, both arms raised, arms open.
- Movement level from normalized landmark displacement between camera frames.
- Visible face cues: smile probability and eye-open probability.
- Explicit user start/stop. Camera processing stops when leaving the screen or pausing the app.
- On-device processing; no video recording, still-image saving, or frame upload.

The face module reports only observable visual signals, not actual emotion or psychological state. A smile score must not be interpreted as proof that someone is happy, and eye-open values do not diagnose tiredness or health.

## Privacy
The camera is used only after the user taps the start button and grants Android camera permission. Audio capture is disabled. No microphone permission is requested by this feature. No camera frames or biometric templates are stored or transmitted.

## Android compatibility
Build pipeline uses Flutter 3.24.5 and compatible package versions. Android minSdk is set to 23 for ML Kit pose detection. The body-pose library is beta; performance may vary with device, lighting, distance and framing.

## Pawukon calculation
The calendar engine is anchored to BMKG Almanak 2025: 7 December 2025 = Minggu Pon, Wuku 14 Mandasia. Naas/Wangkès remains an attributed regional method, not a universal pakem.
