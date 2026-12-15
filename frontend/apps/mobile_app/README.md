# roomsOne for Android

One app for owners and tenants (ADR-045). It has no screens of its own: they come from `../admin_web` and `../resident_app`.

```bash
cd frontend/apps/mobile_app
flutter run --dart-define-from-file=../../.env.web --dart-define=API_BASE_URL=https://flatapp-api.onrender.com/api/v1
flutter build apk --release --dart-define-from-file=../../.env.web --dart-define=API_BASE_URL=https://flatapp-api.onrender.com/api/v1
```

The launcher icon and splash are vector drawings in `android/app/src/main/res/drawable`.
