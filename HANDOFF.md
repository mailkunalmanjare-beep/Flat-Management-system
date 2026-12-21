# Handoff: start here on a new computer or in a new chat

Written 2026-12-20. Rules are in `CLAUDE.md`, every change in `docs/changelog.md`, every feature in `docs/FEATURES-AND-FLOWS.md`.

**roomsOne** (the websites still say FlatDesk): flats, tenants, rent, light bills, payments and complaints for Indian flat owners. The owner writes short, informal English: answer in simple words, finish one small feature at a time, and show it in the demo.

## Set up a computer (Windows)

1. Install Git and Node.js (the project was last used with Node 26).
2. `git clone -c core.longpaths=true https://github.com/mailkunalmanjare-beep/Flat-Management-system.git C:\roomsone`
3. Copy `.env` by USB from the old computer into the project folder. It holds secrets: never commit, print or send it.
4. `npm install --prefix C:\roomsone\app`
5. Only to put websites live: `npx vercel@latest login`, with the account that owns the three projects.

**Branch:** there is only `main`, with the latest code. The old Flutter and Spring Boot code (`frontend/`, `backend/`) was removed on 2026-12-21; it is in git history at `c73f230` and in `Downloads/old ganesh dhadke` on the first computer.
**Two computers:** `git pull` before starting, commit and push when finished, never work on both at once.

## Commands (Git Bash, in the project folder)

| What | Command |
|---|---|
| App types and tests | `cd app && npm run check` |
| Server tests | `bash scripts/test-server.sh db` |
| Demo with made-up data | `cd app && node scripts/build-web.mjs owner ~/roomsone-demo demo`, then in the project folder `node scripts/serve.mjs ~/roomsone-demo 6823` → http://localhost:6823 |
| Migrations, LIVE | `bash scripts/supabase.sh db push --remote --dry-run`, then with `--yes` |
| Server, LIVE | `bash scripts/supabase.sh functions deploy --remote --no-verify-jwt --yes` |
| Website, LIVE | `bash scripts/deploy-web.sh <owner\|tenant\|ops>` |

Put live only when the owner asks, in this order: migrations, server, websites. A migration needs the owner's clear OK. Without `--no-verify-jwt` sign-in breaks.

## State

- Live: owner https://flatapp-admin-three.vercel.app · tenant https://flatapp-resident.vercel.app · operator https://flatapp-ops.vercel.app · Supabase project `zjycdbtlbmyapgwlhzul`.
- Live and pushed up to `960fac8`: light bills (meter photo, stickers, reminders), tenant login ID + password, call button, easy floor and flat setup.
- Moving a tenant out exists: flat page → Lease → Move out (settles the deposit; cannot be undone).

## Not tested yet

A real meter photo, a real phone camera, a real tenant on the live account, real SMS codes, and the pgTAP file of the light bills migration.

## Next: ideas, none approved. Ask the owner first

1. Rooms and beds: today a flat has only one active lease.
2. Staff login.
3. Automatic WhatsApp messages.
4. Payment alerts for the owner, rent for part of a month, move-in/out checklist with photos.
5. A Move out button on the tenant's page, with a reminder for the last light reading.

## Waiting for the owner

- Replace the Supabase secret key and the OpenAI key: both were pasted in a chat.
- Google login for owners works since 2026-12-21 (set in Supabase > Authentication > Providers). Before real customers: make a new Google client secret, the current one was attached in a chat.
- Keep the SMS gateway phone online. Suspend the old Render service when it is no longer needed.

## Android

Not working yet for `app/` on Windows (path limit); build only when asked. The Play Store **upload key** is only in `D:/dev/keys` on the first computer. It is not in git: keep a private backup.
