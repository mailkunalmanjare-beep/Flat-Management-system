@echo off
rem Signed roomsOne release: .aab for Google Play, .apk for a direct install. See README.md.
cd /d "%~dp0"
set FLAGS=--release --dart-define-from-file=../../.env.web --dart-define=API_BASE_URL=https://flatapp-api.onrender.com/api/v1
call flutter build appbundle %FLAGS% || exit /b 1
call flutter build apk --split-per-abi %FLAGS% || exit /b 1
