# Architecture

> **Living doc.** Update this file in the same PR whenever a component, integration, data flow or module boundary changes. Record *why* in [decisions.md](decisions.md) and *what shipped* in [changelog.md](changelog.md).
>
> Last updated: 2026-12-02 · Phase in progress: **Phase 1** · Source of requirements: [PRD.md](PRD.md) · Original design: [source/system-design.md](source/system-design.md) (exported from the Google/Word doc)

---

> **Since 2026-12-20 (ADR-048) the live system is:** one Expo / React Native Web code base in `app/` built as three websites (owner, tenant, operator) on Vercel, and three Supabase Edge Functions in `supabase/functions/`: `api` (all app requests, same paths and JSON as the Spring API), `hooks` (Razorpay webhook, SMS codes) and `worker` (queue jobs, called by Cron). Supabase project `zjycdbtlbmyapgwlhzul`. Only the Edge Functions write. Where the sections below say Flutter or Spring Boot, they describe the previous version, removed on 2026-12-21 (ADR-051; git history at `c73f230`).

## 1. One-line summary

Flutter apps log in and read through **Supabase**, send every write to **Spring Boot**, and move files straight to **Supabase Storage** with signed URLs. Supabase holds the data, auth, realtime, schedules and queues; Spring Boot owns business rules, money and outside integrations.

## 2. System diagram

```text
┌──────────────────┐   ┌──────────────────┐   ┌──────────────────┐
│ Admin website    │   │ Resident app     │   │ Guard app        │
│ Flutter Web (P1) │   │ Flutter Web      │   │ Flutter Web      │
│                  │   │ (P2)             │   │  (P3)            │
└────────┬─────────┘   └────────┬─────────┘   └────────┬─────────┘
         └──────────────┬───────┴──────────────┬───────┘
     login, reads,      │                      │  writes, actions
     realtime           ▼                      ▼  (Bearer JWT)
┌──────────────────────────────────┐  SQL  ┌───────────────────────┐
│ SUPABASE (Mumbai)                │◀─────▶│ SPRING BOOT API       │
│ Auth  · email, phone OTP, MFA    │       │ JWT check, org filter │
│ Postgres + RLS · all data        │       │ writes + money logic  │
│ Data API · read-only lists       │       │ queue consumers       │
│ Realtime · changes, presence     │       │ Storage signed URLs   │
│ Cron · schedules                 │       └───┬───────────────┬───┘
│ Queues (pgmq) · background work  │           ▼               ▼
│ Vault · per-org secrets          │   ┌──────────────┐ ┌─────────────────┐
│ Views/functions · totals, numbers│   │ Sb Storage   │ │ Razorpay, SMS gw│
└──────────────────────────────────┘   │ files        │ │ WhatsApp, FCM   │
                                       └──────▲───────┘ └─────────────────┘
               apps PUT/GET files directly ───┘
```

## 3. Golden rules

1. **Only Spring Boot writes** to the database. App users have **no** insert/update/delete RLS policies.
2. Apps **read** simple lists through the Supabase Data API and receive live updates through Supabase Realtime; RLS limits both to the user's own rows.
3. Every business row has `org_id`. Isolation = **RLS** (apps) + **Hibernate tenant filter** (Spring, whose DB role bypasses RLS).
4. Money logic lives in Spring, inside transactions, and is idempotent (unique constraints + idempotency keys).
5. Schedules live in **Supabase Cron**; anything that calls an outside service goes through a **Supabase Queue** consumed by Spring.
6. Secrets live only on the backend or in **Supabase Vault**. Flutter holds only the Supabase URL + anon key.
7. Files are stored in Supabase Storage under random keys; the database stores the key, never a URL.

## 4. Components

| Component | Does | Never does |
|---|---|---|
| Supabase Auth | Email sign-up/verify/reset, phone OTP (code made by Supabase, delivered by our Send SMS hook → SMS Gateway, ADR-031), MFA, JWT with `org_id`, `app_role`, `user_id` (Custom Access Token Hook) | Store business roles (read from `public.users`); the standard `role` claim stays `authenticated` |
| Supabase Postgres + RLS | Source of truth; tenant/flat/property isolation | — |
| Supabase Data API | Read-only lists for apps | Accept app writes |
| Supabase Realtime | Row changes (notifications, comments, visitor entries, SOS), Presence (guards online), Broadcast (SOS siren) | Accept app writes |
| Supabase Cron | Fire daily/hourly jobs | Call outside services |
| Supabase Queues | Hold background work with retries + dead-letter | — |
| Supabase Vault | Per-org secrets (owner's Razorpay keys) | Expose secrets to apps |
| Spring Boot | Writes, rules, money, permissions, plan gating, queue consumers, integrations, signed URLs, PDFs | Own the schema; hold session state |
| Supabase Storage | Store files (bucket `files`, private) | Serve files without a signed URL; no app-user policies on `storage.objects` |
| Flutter apps | UI, Supabase reads + Realtime, guard offline outbox | Write to DB/Storage without Spring |

## 5. Tech stack

| Layer | Choice |
|---|---|
| Admin website | Flutter Web → Vercel (https://flatapp-admin-three.vercel.app, ADR-028) |
| Resident / guard apps | Flutter Web (installable PWA) → Vercel; resident live at https://flatapp-resident.vercel.app (2026-12-06) — ADR-019, ADR-028 |
| Android app | Flutter `apps/mobile_app` (roomsOne, `in.roomsone.app`): runs the admin_web and resident_app screens by role; phone functions through `DeviceIo` — ADR-045 (2026-12-15, in progress) |
| Operator website | Flutter Web `apps/ops_web` → Vercel `flatapp-ops` (https://flatapp-ops.vercel.app): Super Admin only, email + password + TOTP; reads `/ops/*` (counts only) — ADR-041 (2026-12-09) |
| Backend | Java 21, Spring Boot 4.2, Maven, Spring Modulith 2.2, Spring Data JPA (`ddl-auto=validate`) — ADR-018 |
| Database / Auth / Realtime / Cron / Queues / Vault | Supabase (Pro, Mumbai) |
| Migrations | Supabase CLI (`supabase/migrations`) |
| Files | Supabase Storage REST API (signed upload/download URLs, JDK HttpClient) — ADR-024 |
| Auth email | Custom SMTP (Resend or SES) |
| OTP / SMS | Supabase Auth phone OTP + Send SMS hook → `POST /api/v1/webhooks/supabase/send-sms` → SMS Gateway for Android cloud server; all other SMS through the same gateway (ADR-031) |
| Payment screenshot reading | OpenAI Chat Completions (vision, strict JSON) called by Spring `payment/ScreenshotReader` with `OPENAI_API_KEY`; advisory only, the owner approves (ADR-038) |
| Meter photo reading | `_shared/meter.ts` + `_shared/ai.ts` (shared with screenshots): OpenAI vision, `OPENAI_METER_MODEL` (default `gpt-4o`); the owner confirms every reading (ADR-049) |
| WhatsApp | Meta WhatsApp Cloud API |
| Payments | Razorpay (links, orders, webhooks, Route, AutoPay) |
| Push | Firebase Cloud Messaging |
| PDF / Excel | OpenPDF / Apache POI |
| API contract | springdoc-openapi → generated Dart client |
| Hosting | Docker on Railway/Render → AWS ECS Mumbai later |
| Errors | Sentry (Spring + Flutter) |

## 6. Auth & tenancy

| Who | Sign-in | Scope (RLS + Spring) |
|---|---|---|
| SUPER_ADMIN | Email + password + TOTP | All orgs (operator screens) |
| OWNER_ADMIN | Email + password | Own org |
| SUB_ADMIN (P3) | Email invite | Own org ∩ `user_permissions` ∩ `user_properties` |
| CARETAKER | Mobile number + password | `/caretaker/*` only, own org ∩ `caretakers.property_ids`; no table through RLS (ADR-054) |
| RESIDENT (P2) | Phone OTP | Flats in `user_flats` |
| GUARD (P3) | Phone OTP | Properties in `user_properties` |

Request path: Flutter gets JWT from Supabase → `Authorization: Bearer` to Spring → Spring validates against Supabase **JWKS** → reads claims `org_id`, `app_role`, `sub` → `TenantContext(orgId, userId, appRole)` → Hibernate `@Filter("org")` on every query → 404 on cross-org IDs.

> The business role is the custom claim **`app_role`**, not `role`. Supabase's standard `role` claim must stay `authenticated`, because the Data API and Realtime use it to choose the Postgres role. (ADR-016 — corrects the System Design doc, which says `role`.)

Onboarding: email sign-up → verify → `POST /onboarding` (creates org, OWNER_ADMIN user, settings with default invoice details unless sent, Free plan) → `refreshSession()`.

## 7. Backend modules (Spring Modulith)

```text
common  config  queue  platform  auth  property  occupant  billing  payment
expense  complaint  notice  notification  report  file
resident (P2)  gate staff parking utility lease amenity (P3)
```
Each module: `api/` (controllers + record DTOs) · `service/` · `repo/` · `domain/`. Cross-module calls only through public services; Modulith verification test enforces it.

**Standards:** `BigDecimal` ↔ `numeric(12,2)`, HALF_UP per line · `uuid` ids · `timestamptz` UTC, business TZ Asia/Kolkata · soft delete · `@Version` on money rows · error shape `{code,message,field,traceId}` · pagination `{items,page,size,total}` · `Idempotency-Key` on payment/invoice/sync · `@RequiresFeature` plan gating.

## 8. Reads vs writes

| Path | Used for |
|---|---|
| Supabase Data API (RLS) | Notices, notifications, own invoices/payments/complaints (resident), dashboard views, defaulters, message log, guard offline cache |
| Spring `/api/v1` | Everything that creates/changes data, payments, files, PDFs, exports, invites, webhooks |
| Supabase Realtime | `notifications`, `complaint_comments`, `visitor_entries`, `sos_alerts`; Presence on `gate:{property_id}` |

## 9. Background work

| Mechanism | Jobs |
|---|---|
| Cron → SQL only | Overdue + late fee (01:00), plan expiry, expire passes/invites, refresh materialized views, purge old logs |
| Cron → Queue → Spring | Invoice generation (00:30), reminders (09:00), Razorpay reconciliation (03:00), lease alerts, AutoPay sync, rent increase |
| Spring → Queue → Spring | PDFs, SMS/WhatsApp/push sends, Excel import, report export, visitor 60 s timeout |

Queues: `jobs`, `notify`, `documents`, `gate_timeouts`, each with a `*_dlq`. Consumer: `pgmq.read` (vt 60 s, batch 20) → `pgmq.delete` on success → after 5 tries archive + DLQ. pg_cron schedules are in **UTC** (00:30 IST = 19:00 UTC previous day).

## 10. Key flows (summary)

| Flow | Path |
|---|---|
| Monthly invoices | Cron → `jobs` → Spring builds lines per active lease → `next_number()` → insert `on conflict (flat_id, period) do nothing` → PDF + notify via queues |
| Offline payment | `POST /payments` → lock invoice → amount ≤ due → insert + receipt no. → update status → PDF + notify |
| Online payment | Owner's own Razorpay keys (Vault, ADR-030) → link/order with the amount read from the DB → webhook `POST /webhooks/razorpay/{orgId}` (HMAC with that org's secret) → idempotent on `gateway_payment_id` (one row per bill paid, oldest first) → same logic; nightly reconciliation. No Razorpay → owner's UPI ID; owner records the payment |
| Complaint | Status change → `notifications` row (Realtime) + FCM |
| Visitor (P3) | Guard `POST /gate/entries` → PENDING + push → resident decides → guard sees via Realtime (< 2 s) → 60 s timeout → NO_RESPONSE |
| Guard offline (P3) | drift outbox with `client_uuid` → `POST /gate/sync` → `on conflict (client_uuid) do nothing` |
| SOS (P3) | `POST /sos` → Broadcast to guards + FCM admin + SMS contacts → ack |
| Move-out | End lease → cancel later months' unpaid bills (ADR-040) → settlement → refund → PDF → remove `user_flats` |

## 11. Files (Supabase Storage, ADR-024)

Bucket: `files` (private, 10 MB, PDF/JPG/PNG — migration 0008). No storage policies for app users; only Spring (secret key) signs URLs.
Flow: `POST /files/upload-url` → Spring checks permission/type/size → signed upload URL → app PUTs the bytes → app saves the key via API → `GET /files/download-url` → signed GET (15 min).
Key layout: `{kind}/{org_id}/{uuid}.{ext}`. Limits: images 5 MB, PDFs 10 MB.

## 12. Environments

| Env | Supabase | Backend | Web | Files |
|---|---|---|---|---|
| Dev | `supabase start` (local) | local | `flutter run -d chrome` | Storage in the project |
| Preview | Branch per PR | — | Firebase preview channel | branch Storage |
| Staging | separate project | Railway/Render | Firebase staging | Storage in the project |
| Prod | Pro, Mumbai, PITR | Railway/Render ×2 | Firebase live | Storage in the project |

## 13. Repository layout

```text
repo/
├── CLAUDE.md    instructions for AI agents working in this repo
├── plans/       task.md — live task board
├── docs/        architecture.md, database.md, decisions.md, changelog.md, uiux.md, PRD.md, ponytail.md
│   └── source/  original System Design (.docx, .md export, diagram)
├── supabase/    config.jsonc, functions/ (server), migrations/, seed.sql, tests/
├── scripts/     server tests, Supabase CLI, website deploy, demo server
└── app/         Expo / React Native Web: owner, tenant and operator websites
```

## 14. Status by phase

| Area | Phase 1 | Phase 2 | Phase 3 |
|---|---|---|---|
| Apps | Admin website ⏳ | Resident app ⏳ (built, runs on the dev DB) | Guard app ⬜ |
| Supabase | Postgres, Auth email/MFA, RLS, Data API, Cron, Queues, Vault ⏳ | + Google/email sign-in, Realtime ⏳ (phone OTP via Send SMS hook ⏳ — needs the hook + gateway configured) | + Presence, Broadcast ⬜ |
| Spring modules | platform, auth, property, occupant, billing, payment, expense, complaint, notice, notification, report, file, queue ✅ (code + unit tests; not yet run against the hosted DB) | resident ⏳ (invites, join, resident actions, lease requests, document review) | gate, staff, parking, utility, lease, amenity ⬜ |

Legend: ✅ done · ⏳ in progress · ⬜ not started. **Update this table when a module ships.**
