# CLAUDE.md — Flat Management SaaS

Multi-tenant SaaS for Indian flat owners: properties, tenants, rent and maintenance billing, payments, expenses, complaints, notices (Phase 1 admin website) → resident web app (Phase 2) → guard app and operations (Phase 3).

## Live version since 2026-12-20 (ADR-048): read this first

- **Live code:** `app/` (Expo / React Native Web, TypeScript: owner, tenant and operator websites) + `supabase/functions/` (Edge Functions `api`, `hooks`, `worker`; Hono + `postgres`). Supabase project `zjycdbtlbmyapgwlhzul`. Commands: `app/README.md`.
- **Previous version, not live:** `frontend/` (Flutter) and `backend/` (Spring Boot on Render). Change them only when asked. Below, read "Spring" as "Edge Functions" and "Flutter" as `app/`; the rules (org scoping, RLS, money, secrets, last 4 digits) are the same. Money is whole paise in TypeScript.
- **New computer or new chat:** read `HANDOFF.md` (setup, what is done, what is next).
- **Tests:** `cd app && npm run check`; server: `bash scripts/test-server.sh db` (local Postgres on :54399, no Docker; leave out `db` when it already runs and there is no new migration).
- **Deploy (only when the user asks):** migration first (`bash scripts/supabase.sh db push --remote --dry-run`, then with `--yes`; needs the owner's OK), then functions (`bash scripts/supabase.sh functions deploy --remote --no-verify-jwt --yes`; without `--no-verify-jwt` sign-in breaks), then websites (`bash scripts/deploy-web.sh <owner|tenant|ops>`). The sites keep their addresses (table in "Deploy" below). Vercel skips folders named `node_modules`; the build script moves the icon font out of one.
- The Android build of `app/` does not work yet on Windows (path limit); it waits.

## Read before any work

| File | Read it for |
|---|---|
| `plans/task.md` | **What to do now.** Work is in the **M3 Phase 2 — resident app** section (the M0 header is stale); pick its first unchecked task. |
| `docs/PRD.md` | Requirement IDs (`P1-BILL-03`), acceptance criteria, business rules |
| `docs/architecture.md` | Components, golden rules, flows, modules, environments |
| `docs/database.md` | Tables, constraints, RLS patterns, migration log |
| `docs/uiux.md` | Tokens, components, screen specs, screen status |
| `docs/decisions.md` | Why things are the way they are (ADRs) |
| `docs/ponytail.md` | How to write code here (simplest thing that works) + PR checklist |
| `docs/source/` | Original System Design — read-only history. Where it differs, the docs above win (see ADR-016). |

## Stack (fixed — changing it needs an ADR)

Flutter Web for all three apps (ADR-019) + one Android app `mobile_app` (roomsOne, ADR-045) · Spring Boot 4.2 / Java 21 / Maven (modular monolith) · Supabase: Postgres, Auth, RLS, Data API, Realtime, Cron, Queues (pgmq), Vault, Storage · SMS Gateway for Android (ADR-031) · Razorpay · WhatsApp Cloud API · FCM · Hosting: Render (API) + Vercel (web), ADR-028.

## Non-negotiable rules

1. **Only Spring Boot writes to the database.** Apps read through the Supabase Data API / Realtime under RLS. No insert/update/delete RLS policies for app users.
2. **Every business table** has `org_id`, RLS enabled, and a pgTAP test that org A cannot read org B.
3. **Spring tenant scoping is mandatory** (its DB role bypasses RLS): get the caller with `Tenant.admin/owner/resident(jwt)` (`common/Tenant.java`) and pass `t.orgId()` to every repository query (`...AndOrgId`). No Hibernate `@Filter` — it skips `findById`. Cross-org IDs return 404.
4. **JWT custom claims are `org_id`, `app_role`, `user_id`.** Never overwrite the standard `role` claim (ADR-016).
5. **Money:** `BigDecimal` ↔ `numeric(12,2)`, HALF_UP per line, transactions, row locks, idempotency (unique constraints + `Idempotency-Key`).
6. **Schema lives in `supabase/migrations/`** (Supabase CLI). Hibernate runs with `ddl-auto=validate`. Migrations are additive.
7. **Schedules = Supabase Cron. Background work = Supabase Queues** consumed by Spring. No JobRunr, Redis or brokers.
8. **Files go to Supabase Storage** (private bucket `files`) via signed URLs issued by Spring (ADR-024); the database stores the object key only.
9. **Secrets** only on the backend or in Supabase Vault. Flutter gets the Supabase URL + publishable key only (`frontend/.env.web`).
10. **No new dependency without an ADR** in `docs/decisions.md`.

## Where things are (read first)

- **This folder (`flat-management/`) is the real repo** (GitHub `Flat-Management-system`, branches `main` + `p2-resident-app` kept equal). The parent folder `flat-management-docs/` is an old snapshot with a 290 MB zip commit — never work, commit or push there.
- **There is one hosted Supabase project and it is production** (Sydney, ap-southeast-2). No staging, no Docker locally. Never apply migrations, seed or demo SQL to it without the owner's explicit OK; a change that needs a migration is not deployable until it is applied.
- Secrets: `.env` (backend, incl. `RENDER_API_KEY`) and `frontend/.env.web` — gitignored; read values into env, never print them.
- **Apps:** `frontend/apps/admin_web` (owner/staff), `resident_app` (tenants), `ops_web` (Super Admin, no org; `Tenant.superAdmin`), sharing `packages/core` (ApiClient, AppSession) and `packages/ui_kit` (AppShell, TableCard, StatusChip, `web_io.dart`: pickFile/openUrl).
- **Android app:** `frontend/apps/mobile_app` (roomsOne) has no screens; it runs `AdminApp` / `ResidentApp` from the packages above. Keep screens browser-free: no `package:web`, `dart:js_interop` or `Uri.base.origin` outside `main.dart` and conditional imports; use `web_io.dart`. Build: see its README. Emulator: `D:/dev/android-emu`.
- **Backend modules** are packages under `com.flatapp` (auth, billing, payment, occupant, police, ops, queue, file…); `ModularityTests` fails on cycles. New feature = new package.
- **Request → review pattern** (copy `police/` for similar features): resident submits via Spring (`details` jsonb validated by Java records, files via `FileService` signed URLs with a new kind); owner reads under RLS (no actions, `owner_seen_at` badge); only the operator approves (uploads the result file) or rejects with a reason; each decision inserts a notification + `audit_logs {op, reason}`. One open row per tenant = partial unique index.
- **Privacy:** ID numbers are stored as last 4 only; the full number lives on the uploaded scan.

## Workflow for every task

1. Take the task from `plans/task.md`; mark it `[~]` (in progress) with today's date.
2. Find its PRD ID and acceptance criteria. No ID → ask, don't build.
3. Follow the ladder in `docs/ponytail.md`. Write the smallest change that meets the acceptance criteria, plus its test.
4. Before finishing, update the **living docs** that the change touches:
   - `docs/changelog.md` → a line under `[Unreleased]` (always)
   - `docs/database.md` → table section + Migration log (if schema changed)
   - `docs/architecture.md` → status table / components (if structure changed)
   - `docs/uiux.md` → Screen status (if a screen changed)
   - `docs/decisions.md` → new ADR (if a choice was made)
   - `plans/task.md` → tick the task `[x]`, add any follow-up tasks found
   - New ADRs go **above** the `## Template` heading at the end of `decisions.md` (never inside its code block).
5. Report: what changed, what was skipped and when to add it (≤ 3 lines).

## Commands (once the code exists)

```bash
supabase start                      # local Postgres, Auth, Realtime, Studio
supabase migration new <name>       # new migration file
supabase db reset                   # re-apply migrations + seed locally
supabase test db                    # pgTAP tests (RLS)
cd backend && ./mvnw test           # unit + Testcontainers tests (needs Docker)
cd backend && ./mvnw spring-boot:run # API on :8080 (Swagger UI: /swagger-ui.html)
cd frontend && flutter pub get      # install Flutter workspace (ADR-020)
cd frontend/apps/admin_web && flutter run -d chrome --web-port 5000 --dart-define-from-file=../../.env.web
```

## Tests without Docker

```bash
cd backend && ./mvnw -B clean test -Dtest='!FlatappApplicationTests,!*DevDbTests,!*LocalDbTests' -Dsurefire.failIfNoSpecifiedTests=false
cd frontend/apps/admin_web && flutter analyze && flutter test   # same for apps/resident_app, apps/ops_web, packages/ui_kit
```
Use `clean`: the IDE leaves stale ecj-compiled classes ("Unresolved compilation problems"). After ARB edits run `flutter gen-l10n`. `FlatappApplicationTests`, `*DevDbTests`, `*LocalDbTests` and `supabase test db` need Docker or a non-production DB.

## Migrations on production

The owner applies them: write `supabase/migrations/<ts>_<name>.sql` + `supabase/tests/database/00NN_*.test.sql`, then a scratchpad script that posts the file to the Supabase Management API (`database/query`, token from `.env`) and selects a check (RLS on, index/policy counts). Ask the owner to run it with `! bash <script>`. After it succeeds mark the row `✅ prod <date>` in `docs/database.md`, then push and deploy.

## Pitfalls seen here

- Java regex/escapes written through bash heredocs or Python lose `\\`; write them with the Edit tool.
- `Map.of` / `List.of` reject nulls (a mocked service returning null gave a 500).
- Dart: records holding a `Map` compare by identity in `expect`; compare fields. Flutter `Stepper` builds controls for every step: key buttons with `details.stepIndex`.
- After a crash or power cut, scan changed files for NUL bytes (`tr -cd '\000' < f | wc -c`) and restore damaged ones from git before continuing.

## Deploy (only when the user asks)

| What | Live URL | How |
|---|---|---|
| API | https://flatapp-api.onrender.com | Render service `srv-dca66omk1f9s738tp9k0` auto-deploys GitHub `main`: push, then poll `api.render.com/v1/services/<id>/deploys?limit=1` until `live`; check `/actuator/health` = UP |
| Admin web | https://flatapp-admin-three.vercel.app | `flutter build web --release --dart-define-from-file=../../.env.web --dart-define=API_BASE_URL=https://flatapp-api.onrender.com/api/v1 -o D:/dev/flatapp-admin`, then `cd D:/dev/flatapp-admin && npx vercel deploy --prod --yes` |
| Resident web | https://flatapp-resident.vercel.app | same from `apps/resident_app` into `D:/dev/flatapp-resident` |
| Operator (Super Admin) | https://flatapp-ops.vercel.app | same from `apps/ops_web` into `D:/dev/flatapp-ops` (ADR-041; its origin is in Render `CORS_ALLOWED_ORIGINS`) |

`frontend/.env.web` must hold `RESIDENT_APP_URL=https://flatapp-resident.vercel.app`, or the admin page's Resident sign-in opens `localhost:5001`.

Vercel (free plan, 100 deploys a day) holds only `flatapp-admin`, `flatapp-resident` and `flatapp-ops`, deployed from the CLI. Never link a Vercel project to GitHub: every push would deploy it on both branches and use up the daily limit (4 such old projects were deleted on 2026-12-08).

Render `DB_URL` must use the Supabase **transaction pooler** (`:6543`, `prepareThreshold=0`); the session pooler (`:5432`) allows 15 clients and deploys fail with `EMAXCONNSESSION`. Render does not redeploy for pushes that only touch `frontend/`, and an env-var change needs a manual deploy (`POST /v1/services/<id>/deploys`). Order: migration, API, then web (new screens call new endpoints). Push both branches: `git push origin HEAD:main HEAD:p2-resident-app`; poll Render until the latest deploy is `live` **with the pushed commit id**. Verify web: live `main.dart.js` size equals the local build.

## Conventions

- Language: English in code; user-facing strings in ARB files (`en`, `hi`, `mr`).
- Time: store UTC (`timestamptz`); business timezone `Asia/Kolkata`; pg_cron schedules written in UTC.
- Currency: INR only, Indian digit grouping in the UI (₹1,25,000).
- Branch names: `p1-bill-03-invoice-generation`. Commit/PR titles start with the PRD ID. New PRD IDs need a row in `docs/PRD.md`.
- Never commit `.env`, keys, or real customer data. Test data lives in `supabase/seed.sql`.
