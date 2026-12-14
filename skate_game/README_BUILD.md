# NEON PUSH — Android build

## GitHub Actions

The `NEON PUSH Android Build` workflow runs on every push to `main` and can also be started manually.

1. Open the repository's **Actions** tab.
2. Select **NEON PUSH Android Build** and open the latest successful run.
3. Download the `neon-push-apk` artifact. The APK inside is named `neon_push.apk`.

The workflow runs Godot 4.8 headless import, gameplay script parsing, skater/animation/ragdoll checks, 3D scene smoke tests and the Android export before uploading the artifact. The same build is published as a public GitHub Release asset.

## Local Android export

Install Godot 4.8, matching export templates, Android SDK, Android build-tools, NDK and Java 17. Put the CC0 skater and board GLB files under `assets/` and run:

```sh
godot --headless --path . --export-debug "Android" build/neon_push.apk
```

For a signed store release, configure the repository Actions Secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`, then set the repository variable `ANDROID_RELEASE_ENABLED=true`. The signed output is `neon_push_release.apk`.

Never commit a keystore or passwords to the repository.
