# frontend

Flutter **pub workspace** (ADR-020): one `flutter pub get` here resolves every app and package.

```text
frontend/
├── pubspec.yaml        workspace root
├── .env.web            public config for the web builds (git-ignored; copy .env.web.example)
├── apps/
│   ├── admin_web/      Flutter Web → Firebase Hosting           (Phase 1)  ← built
│   ├── resident_app/   Flutter Web (PWA) → Firebase Hosting     (Phase 2, ADR-019)
│   └── guard_app/      Flutter Web (PWA) → Firebase Hosting     (Phase 3, ADR-019)
└── packages/
    ├── core/           Supabase init, AppSession (auth state), ApiClient (dio + token, refresh on 401)
    └── ui_kit/         Soft Blue v1 theme, AppCard, AuthLayout, ErrorBanner (uiux.md)
```

## Run

```powershell
cd frontend
flutter pub get
cd apps/admin_web
flutter run -d chrome --web-port 5000 --dart-define-from-file=../../.env.web
```

Port 5000 matches the backend's CORS list (`CORS_ALLOWED_ORIGINS`). Also add `http://localhost:5000`
to Supabase → Authentication → URL Configuration → Redirect URLs, so email links come back to the app.

## Check

```powershell
cd frontend
dart analyze
cd apps/admin_web; flutter test
```
