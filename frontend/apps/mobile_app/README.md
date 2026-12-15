# roomsOne for Android

One app for owners and tenants (ADR-045). It has no screens of its own: they come from `../admin_web` and `../resident_app`.

```bash
cd frontend/apps/mobile_app
flutter run --dart-define-from-file=../../.env.web --dart-define=API_BASE_URL=https://flatapp-api.onrender.com/api/v1
flutter build apk --release --dart-define-from-file=../../.env.web --dart-define=API_BASE_URL=https://flatapp-api.onrender.com/api/v1
```

The launcher icon and splash are vector drawings in `android/app/src/main/res/drawable`.

## Screens without an account

`test/sample_server.dart` is a made-up tenant on a local server; nothing live is used.

```bash
flutter test test/tenant_screens_test.dart                        # every tenant page, all sizes and languages
SHOTS=C:/shots flutter test test/tenant_screens_test.dart         # the same, and saves pictures
flutter build apk --debug -t test/demo_main.dart                  # the sample tenant on an emulator; never for users
```
