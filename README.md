# PADMA PAWUKON

A Flutter starter application for researching and exploring the traditional Javanese Pawukon cycle.

## Visual identity
- App emblem: Javanese wayang gunungan.
- Interface: deep maroon, warm ivory, and antique gold.
- Decorative system: Kawung batik-inspired motifs.
- Brand signature: supplied PADMA PROJECT red logo with “CREATED BY PADMA PROJECT”.

## Android build
GitHub Actions supports two signing modes:
- **testing**: optimized Release APK with the generated debug certificate, for controlled testing only.
- **production**: optimized Release APK signed with the permanent PADMA PROJECT key, requiring the four Actions secrets in [docs/ANDROID_RELEASE_SIGNING.md](docs/ANDROID_RELEASE_SIGNING.md).

The build excludes the debugger-only Kotlin coroutines resource `DebugProbesKt.bin`. The unused `shared_preferences` dependency was removed to reduce unnecessary Android native components.

## Research status
The full 210-position Pawukon table, source-backed month/century/year neptu values, historical anchor, and Javanese-to-Gregorian conversion rules still require primary-source verification. See [docs/RESEARCH_STATUS.md](docs/RESEARCH_STATUS.md).
