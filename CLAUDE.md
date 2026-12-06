# CLAUDE.md — Flat Management SaaS

Multi-tenant SaaS for Indian flat owners: properties, tenants, rent and maintenance billing, payments, expenses, complaints, notices (Phase 1 admin website) → resident web app (Phase 2) → guard app and operations (Phase 3).

## Read before any work

| File | Read it for |
|---|---|
| `plans/task.md` | **What to do now.** Pick the first unchecked task of the current milestone. |
| `docs/PRD.md` | Requirement IDs (`P1-BILL-03`), acceptance criteria, business rules |
| `docs/architecture.md` | Components, golden rules, flows, modules, environments |
| `docs/database.md` | Tables, constraints, RLS patterns, migration log |
| `docs/uiux.md` | Tokens, components, screen specs, screen status |
| `docs/decisions.md` | Why things are the way they are (ADRs) |
| `docs/ponytail.md` | How to write code here (simplest thing that works) + PR checklist |
| `docs/source/` | Original System Design — read-only history. Where it differs, the docs above win (see ADR-016). |

## Stack (fixed — changing it needs an ADR)

Flutter Web for all three apps (ADR-019) · Spring Boot 4.2 / Java 21 / Maven (modular monolith) · Supabase: Postgres, Auth, RLS, Data API, Realtime, Cron, Queues (pgmq), Vault, Storage · SMS Gateway for Android (ADR-031) · Razorpay · WhatsApp Cloud API · FCM.

## Non-negotiable rules

1. **Only Spring Boot writes to the database.** Apps read through the Supabase Data API / Realtime under RLS. No insert/update/delete RLS policies for app users.
2. **Every business table** has `org_id`, RLS enabled, and a pgTAP test that org A cannot read org B.
3. **Spring tenant filter is mandatory** (its DB role bypasses RLS). Cross-org IDs return 404.
4. **JWT custom claims are `org_id`, `app_role`, `user_id`.** Never overwrite the standard `role` claim (ADR-016).
5. **Money:** `BigDecimal` ↔ `numeric(12,2)`, HALF_UP per line, transactions, row locks, idempotency (unique constraints + `Idempotency-Key`).
6. **Schema lives in `supabase/migrations/`** (Supabase CLI). Hibernate runs with `ddl-auto=validate`. Migrations are additive.
7. **Schedules = Supabase Cron. Background work = Supabase Queues** consumed by Spring. No JobRunr, Redis or brokers.
8. **Files go to Supabase Storage** (private bucket `files`) via signed URLs issued by Spring (ADR-024); the database stores the object key only.
9. **Secrets** only on the backend or in Supabase Vault. Flutter gets the Supabase URL + publishable key only (`frontend/.env.web`).
10. **No new dependency without an ADR** in `docs/decisions.md`.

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

## Conventions

- Language: English in code; user-facing strings in ARB files (`en`, `hi`, `mr`).
- Time: store UTC (`timestamptz`); business timezone `Asia/Kolkata`; pg_cron schedules written in UTC.
- Currency: INR only, Indian digit grouping in the UI (₹1,25,000).
- Branch names: `p1-bill-03-invoice-generation`. Commit/PR titles start with the PRD ID.
- Never commit `.env`, keys, or real customer data. Test data lives in `supabase/seed.sql`.
