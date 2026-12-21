# CLAUDE.md — Flat Management SaaS

Multi-tenant SaaS for Indian flat owners: properties, tenants, rent and maintenance billing, payments, expenses, complaints, notices (Phase 1 admin website) → resident web app (Phase 2) → guard app and operations (Phase 3).

## Live version since 2026-12-20 (ADR-048): read this first

- **Live code:** `app/` (Expo / React Native Web, TypeScript: owner, tenant and operator websites) + `supabase/functions/` (Edge Functions `api`, `hooks`, `worker`; Hono + `postgres`). Supabase project `zjycdbtlbmyapgwlhzul`. Commands: `app/README.md`.
- The old Flutter and Spring Boot code (`frontend/`, `backend/`) was removed on 2026-12-21; it is in git history at `c73f230`. Older docs and ADRs still name them: read "Spring" as "Edge Functions" and "Flutter" as `app/`. Money is whole paise in TypeScript.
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

Expo / React Native Web, TypeScript, one code base for all apps (ADR-048) · Supabase: Postgres, Auth, RLS, Data API, Realtime, Cron, Queues (pgmq), Vault, Storage, Edge Functions (Deno, Hono, `postgres`) · SMS Gateway for Android (ADR-031) · Razorpay · WhatsApp Cloud API · Hosting: Supabase (server) + Vercel (web).

## Non-negotiable rules

1. **Only the Edge Functions write to the database.** Apps read through the Supabase Data API / Realtime under RLS. No insert/update/delete RLS policies for app users.
2. **Every business table** has `org_id`, RLS enabled, and a pgTAP test that org A cannot read org B.
3. **Server org scoping is mandatory** (its DB role bypasses RLS): take the org from the signed-in caller, never from the request, and filter every query by `org_id`. Cross-org IDs return 404.
4. **JWT custom claims are `org_id`, `app_role`, `user_id`.** Never overwrite the standard `role` claim (ADR-016).
5. **Money:** whole paise in TypeScript ↔ `numeric(12,2)`, half-up per line, transactions, row locks, idempotency (unique constraints + `Idempotency-Key`).
6. **Schema lives in `supabase/migrations/`** (Supabase CLI). Migrations are additive.
7. **Schedules = Supabase Cron. Background work = Supabase Queues** consumed by the `worker` function. No Redis or brokers.
8. **Files go to Supabase Storage** (private bucket `files`) via signed URLs issued by the server (ADR-024); the database stores the object key only.
9. **Secrets** only on the backend or in Supabase Vault. The app gets the Supabase URL + publishable key only.
10. **No new dependency without an ADR** in `docs/decisions.md`.

## Where things are (read first)

- **This folder (`flat-management/`) is the real repo** (GitHub `Flat-Management-system`, one branch: `main`). The parent folder `flat-management-docs/` is an old snapshot with a 290 MB zip commit — never work, commit or push there.
- **There is one hosted Supabase project and it is production** (Sydney, ap-southeast-2). No staging, no Docker locally. Never apply migrations, seed or demo SQL to it without the owner's explicit OK; a change that needs a migration is not deployable until it is applied.
- Secrets: `.env` in the project folder, gitignored; read values into env, never print them.
- **App:** `app/src/owner`, `app/src/tenant`, `app/src/ops`; texts in `app/src/l10n` (`en`, `hi`, `mr`); made-up data in `app/src/demo`; tests in `app/tests`.
- **Server:** `supabase/functions/api`, `hooks`, `worker`; shared rules in `_shared/`; tests in `_tests/`.
- **Request → review pattern** (copy police verification for similar features): resident submits through the server (`details` jsonb is validated, files via signed URLs with their own kind); owner reads under RLS (no actions, `owner_seen_at` badge); only the operator approves (uploads the result file) or rejects with a reason; each decision inserts a notification + `audit_logs {op, reason}`. One open row per tenant = partial unique index.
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

## Commands

See the table in `HANDOFF.md`. New migration: `supabase/migrations/<timestamp>_<name>.sql`.

## Migrations on production

Write `supabase/migrations/<ts>_<name>.sql` + `supabase/tests/database/00NN_*.test.sql`, run the server tests, then show the owner the dry run. Only after their clear OK run it with `--yes`, and mark the row `✅ prod <date>` in `docs/database.md`.

## Pitfalls seen here

- After a crash or power cut, scan changed files for NUL bytes (`tr -cd '\000' < f | wc -c`) and restore damaged ones from git before continuing.

## Deploy (only when the user asks)

| What | Live URL | Command |
|---|---|---|
| Server | https://zjycdbtlbmyapgwlhzul.supabase.co/functions/v1/api | `bash scripts/supabase.sh functions deploy --remote --no-verify-jwt --yes` |
| Owner website | https://flatapp-admin-three.vercel.app | `bash scripts/deploy-web.sh owner` |
| Tenant website | https://flatapp-resident.vercel.app (also `/privacy.html`: Google Play links to it) | `bash scripts/deploy-web.sh tenant` |
| Operator website | https://flatapp-ops.vercel.app | `bash scripts/deploy-web.sh ops` |

Order: migration, server, websites. Push: `git push origin main`. Afterwards compare the live files with the local build.
Vercel (free plan, 100 deploys a day): never link a project to GitHub, every push would deploy it.
The old Render service `flatapp-api` still runs from its last deploy and is not used by the websites; its code is gone from `main`, so do not redeploy it.

## Conventions

- Language: English in code; user-facing strings in `app/src/l10n` (`en`, `hi`, `mr`).
- Time: store UTC (`timestamptz`); business timezone `Asia/Kolkata`; pg_cron schedules written in UTC.
- Currency: INR only, Indian digit grouping in the UI (₹1,25,000).
- Branch names: `p1-bill-03-invoice-generation`. Commit/PR titles start with the PRD ID. New PRD IDs need a row in `docs/PRD.md`.
- Never commit `.env`, keys, or real customer data. Test data lives in `supabase/seed.sql`.
