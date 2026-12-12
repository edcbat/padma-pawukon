# PADMA PAWUKON Android Release Signing

A permanent signing identity has been generated for PADMA PROJECT.

## Required GitHub Actions repository secrets

Add these four repository secrets at:
https://github.com/edcbat/padma-pawukon/settings/secrets/actions

- ANDROID_KEYSTORE_BASE64
- ANDROID_KEYSTORE_PASSWORD
- ANDROID_KEY_ALIAS
- ANDROID_KEY_PASSWORD

The values are supplied separately in the private signing backup bundle. Never put them in source code, README files, Issues, Discussions, or commits.

## Build flow

The release workflow decodes the keystore into a temporary runner file, configures Gradle to use the release key, runs Flutter analysis and tests, and builds an obfuscated ARM64 release APK. The private keystore is not committed to the repository and is not uploaded as a build artifact.

## Important

- Keep at least two offline backups of the JKS file and password record.
- Never regenerate the keystore after distributing the app.
- Loss of the signing key can prevent publishing updates under the same signing identity.
- Signing proves package continuity; it does not certify the app as malware-free or guarantee that Avast will not flag it.
