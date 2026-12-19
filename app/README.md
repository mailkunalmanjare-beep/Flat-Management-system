# roomsOne app (Expo / React Native)

One code base: three websites and the Android app (ADR-048).

| What | Command (in `app/`) |
|---|---|
| Types and tests | `npm run check` |
| Website | `node scripts/build-web.mjs <owner\|tenant\|ops> <folder>` |
| Website with made-up data, for this computer only | add `demo` at the end |
| Secrets check of a build | `node scripts/check-bundle.mjs <folder>` |
| Android | `node scripts/build-android.mjs release` |

Put a website live: copy the Vercel link (`.vercel/`) of `flatapp-admin`, `flatapp-resident` or `flatapp-ops` into the build folder, then run `npx vercel deploy --prod --yes` there.

Android on Windows still fails: native build paths are longer than 260 characters.
The release build needs the upload key in `D:/dev/keys`.
