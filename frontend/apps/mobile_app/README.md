# roomsOne for Android

One app for owners and tenants (ADR-045). It has no screens of its own: they come from `../admin_web` and `../resident_app`.

```bash
cd frontend/apps/mobile_app
flutter run --dart-define-from-file=../../.env.web --dart-define=API_BASE_URL=https://flatapp-api.onrender.com/api/v1
```

## Release

1. Raise the number after `+` in `pubspec.yaml` (Google Play refuses a number it has seen).
2. Run `build-release.cmd`. It makes the signed `app-release.aab` (Google Play) and `app-arm64-v8a-release.apk` (direct install) with the live addresses.

The upload key is in `D:/dev/keys` (or the folder in `ROOMSONE_KEYS`): `roomsone-upload.jks` and `key.properties`. Never commit it; keep a backup. Without the key or the addresses a release build stops with a message.

The launcher icon and splash are vector drawings in `android/app/src/main/res/drawable`.

## Screens without an account

`test/sample_server.dart` is a made-up tenant (or, with `sampleOwner`, their owner) on a local server; nothing live is used.

```bash
flutter test test/tenant_screens_test.dart                        # every tenant page, all sizes and languages
flutter test test/owner_screens_test.dart                         # every owner page, all sizes, and the website on a computer
SHOTS=C:/shots flutter test test/tenant_screens_test.dart         # the same, and saves pictures
flutter build apk --debug -t test/demo_main.dart                  # the sample tenant on an emulator; never for users; owner: --dart-define=OWNER=true
```
