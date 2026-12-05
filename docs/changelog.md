# Changelog

> **Living doc.** Every merged PR adds a line under **[Unreleased]** in the right group, with its requirement ID from [PRD.md](PRD.md) (e.g. `P1-BILL-03`). On release, rename `[Unreleased]` to the version + date and start a new empty `[Unreleased]`.
>
> Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) · Versioning: [SemVer](https://semver.org/) — `0.x` until Phase 1 goes live, `1.0.0` = Phase 1 production.
> Groups: Added · Changed · Fixed · Removed · Security · Database (migration numbers from [database.md](database.md)).

## [Unreleased]

### Added
- Resident dashboard (P2-RBL-01, 2026-12-05): total due, rent paid (rent share of each paid bill), total paid and this year, deposit given / agreed / refunded / held, lease facts and a 12-month payments chart; left-side navigation (sidebar on large screens, ☰ drawer on phones). Speed: API remembers org status and org claims for 60 s; both apps show the last copy of a page instantly and refresh it in the background.
- Full tenant form (P1-OCC-01, P2-RNT-04, 2026-12-05): admin Add/Edit occupant now has date of birth, gender, occupation, permanent address, police verification (station, reference, status, verified on) and document uploads (Aadhaar, PAN, passport, photo, signature, police verification, agreement); uploading an Aadhaar photo fills the form from its QR code (ADR-027). Tenant profile opens from the Occupants page with a documents folder (open, download, approve, reject, upload). Resident app profile gains the same fields, "Fill from Aadhaar" and passport / police verification uploads. Migration 0014 + pgTAP 0014.
- Tenant profile & KYC (P2-RNT-04, P2-ADM-03, 2026-12-05): resident app "My profile & KYC" — details (address, occupation, members, emergency contact) + Aadhaar, PAN (last 4 only), photo, signature; home banner until complete. Admin: KYC chip and profile dialog (open / approve / reject) on the Occupants page and flat page. Migration 0013 + pgTAP 0013.
- Phase 2 resident app (2026-12-05): `frontend/apps/resident_app` (installable Flutter Web, English/Hindi/Marathi) — Google + email sign-in and invite join, flat switcher, family (P2-RES-01..06); home, bills, Razorpay pay with part payment, receipts, deposit (P2-RBL-01..06); complaints with photos, live chat, rating/reopen (P2-RCM-01..03); notices read status, live notification centre, documents, lease requests, delete account (P2-RNT-01..07). Spring `resident` module. Admin website: Resident app page — invites, lease request inbox, document review (P2-ADM-01..03); live complaint chat (P2-ADM-04); notices reach residents as in-app notifications (P2-ADM-05). ADR-026.
- Database: migration 0011 (resident tables, resident RLS, notification triggers, move-out cuts access) with pgTAP 0011 (19 checks); 0012 anonymises deleted accounts after 30 days.
- P1 backend complete (2026-12-04): `occupant` (occupants, leases, deposits, documents), `billing` (charges, invoice calculator with day pro-rating, nightly + "Generate now" generation, ad hoc, cancel, invoice PDF), `payment` (offline payments with `Idempotency-Key`, receipts + PDF, deposit in/out, reversals, move-out settlement + PDF, Razorpay links, HMAC webhook, nightly reconciliation, Checkout order/verify for P2), `expense`, `complaint` (status flow, notes/chat in one thread), `notice` (notices, due reminders, receipt SMS), `notification` (SMS via Twilio, WhatsApp Cloud API, message log, plan quota, retries), `report` (5 reports → JSON/Excel/PDF), `queue` (pgmq consumer, DLQ, Super Admin retry), `file` (R2 presigned URLs), `platform` (settings, plans, 14-day Pro trial, Super Admin) — P1-OCC, P1-BILL, P1-PAY, P1-EXP, P1-CMP, P1-NOT, P1-RPT, P1-SET, P1-OPS. 49 unit/slice tests.
- Dashboard: Call (tel:) and WhatsApp (wa.me chat with a pre-filled reminder) buttons on Top overdue flats and Leases ending; migration 0010 adds occupant_phone to v_defaulters — 2026-12-05.
- Occupants page: one section per property (name + count, A–Z), occupants as square cards like the Properties page — 2026-12-04.
- `supabase/demo/demo_data.sql`: re-runnable demo data for one dev organization (property, 8 flats, 6 tenants, Oct–Dec invoices and payments, expenses, complaints, notices) — 2026-12-04.
- Dashboard opens after onboarding even before the token hook is enabled: org claims fall back to the users row in RLS and Spring (ADR-025, migration 0009, pgTAP 0009) — 2026-12-04.
- Fixed API startup: nested JPA entities moved to top level (not scanned when nested); queue job handlers looked up lazily (bean cycle). Migrations 0001–0008 applied to the hosted dev DB; pgTAP 38/38 pass (2026-12-04).
- CI workflow (backend, Flutter, pgTAP), `supabase/config.jsonc` with the token hook, local demo seed; P1-OCC-08 leases-ending card on the dashboard (2026-12-05).
- P1-AUTH-06 two-step verification (login code step, Security page) and P1-PROP-06 dues on flat tiles (2026-12-05).
- P1 admin website complete (2026-12-04): dashboard (KPIs, collected-by-month bars, top overdue), occupants, flat detail tabs (overview, lease + deposit + move-out, charges, invoices, payments, complaints), invoices + detail (record payment, payment link, PDF, cancel), payments (receipt, reverse), expenses (bill upload), complaints + thread, notices + message log, reports with Excel/PDF export, settings (organization, billing rules, reminders, subscription, audit log), operator console — all strings in ARB.
- `docs/decisions.md`: ADR-023 (OpenPDF 3.0.7, idempotency column, plain HTTP clients for gateways).

### Changed
- Files moved from Cloudflare R2 to Supabase Storage (ADR-024): `FileService` signs Storage URLs with the secret key; AWS SDK removed; `R2_*` env vars replaced by `STORAGE_BUCKET`.

### Database
- 0008 `20261205090000_storage_bucket.sql`: private bucket `files`.
- 0003 `20261204100000_occupants_leases.sql`, 0004 `20261204110000_billing_payments.sql`, 0005 `20261204120000_expenses_complaints_notices.sql`, 0006 `20261204130000_views_functions.sql`, 0007 `20261204140000_cron_queues.sql`; pgTAP `0003_phase1_tables.test.sql`.

- `backend/`: Spring Boot 4.2 / Java 21 / Maven project from Spring Initializr (`com.flatapp`), dependencies per ADR-018, `application.properties` driven by env variables with local-Supabase defaults.
- `frontend/`: placeholder README with the planned Melos layout.
- `docs/decisions.md`: ADR-018 (Spring Boot 4.2 + Maven).
- Git repository (`main`), root `.gitignore`, `.env.example` with every backend/app variable (no values).
- Backend: Phase 1 module packages (Spring Modulith) + `ModularityTests`.
- Backend `common`: `ApiError {code,message,field,traceId}`, `ApiException`, global error handler (500s never leak details; traceId logged), `PageResponse {items,page,size,total}`.

- P1-AUTH-04, P1-AUTH-05 backend: `POST /api/v1/onboarding` (organization on Free plan + invoice settings + OWNER_ADMIN user, one transaction, 409 on repeat), `GET/PUT /api/v1/me`; CORS for the web apps.
- P1-AUTH-01..04 frontend: pub workspace (ADR-020) with `core` (Supabase, session, API client) and `ui_kit` (Soft Blue v1 theme); `admin_web` sign up, check email, login, forgot/reset password, onboarding, home placeholder; English ARB strings.

- P1-PROP-01..05 backend: `property` module — create/edit/archive properties and flats, blocks, unique flat number, plan flat limit (`PLAN_FLAT_LIMIT`), OCCUPIED only via lease; `common/Tenant` scopes every query by `org_id` from the JWT.
- P1-PROP-01..06 frontend: AppShell sidebar, Properties grid, property page with block filter and flats grid, add/edit/archive dialogs; ui_kit `StatusChip`, `TileCard`, `IconTile`, `EmptyState`.
- P1-PROP-07: flats Excel import — `POST /api/v1/properties/{id}/flats/import` with a row-by-row error report, public `GET /api/v1/flats/import-template`; Apache POI 5.4.1 and direct `web` package (ADR-021); import dialog on the property page.
- P1-PROP-08 (part): flat detail page `/flats/:id` with the Overview card; flat tiles open it.
- P1-AUTH-08: "Continue with Google" on login and signup via the Supabase Google provider (ADR-022); needs the provider switched on in the Supabase dashboard.

### Security
- Backend `SecurityConfig`: stateless Supabase-JWT resource server; health and API docs public, everything else needs a token; `app_role` claim → `ROLE_*` (ADR-016). Covered by `SecurityConfigTests`.

### Changed
- Config: Supabase's new key names `SUPABASE_PUBLISHABLE_KEY` / `SUPABASE_SECRET_KEY` (were anon / service key); backend reads the git-ignored root `.env` locally; JWT algorithm set to ES256 (Supabase asymmetric keys).
- Resident and guard apps are now Flutter Web (installable PWA on Firebase Hosting) instead of Android/Play Store — PRD, architecture, uiux, CLAUDE.md, frontend README updated (ADR-019, supersedes ADR-001).
- `docs/uiux.md`: website v1 theme set to "Soft Blue v1" — new tokens, components and screen layouts (ADR-017).

### Changed
- Files moved from Cloudflare R2 to Supabase Storage (ADR-024): `FileService` signs Storage URLs with the secret key; AWS SDK removed; `R2_*` env vars replaced by `STORAGE_BUCKET`.

### Database
- 0008 `20261205090000_storage_bucket.sql`: private bucket `files`.
- Migration 0001 `20261203140000_platform_auth.sql` written (not applied): platform/auth tables, `next_number`, token hook (`app_role`, ADR-016), read-only RLS; pgTAP test for org isolation and no app writes.
- Migration 0002a `20261204090000_properties.sql` written (not applied): properties, blocks, flats + admin read RLS; pgTAP test.
- Migration 0001b `20261203140100_plans.sql`: plans FREE/BASIC/PRO/PREMIUM and feature flags (PRD §9).

---

## [0.0.1] — 2026-12-02 — Planning

### Added
- Resident dashboard (P2-RBL-01, 2026-12-05): total due, rent paid (rent share of each paid bill), total paid and this year, deposit given / agreed / refunded / held, lease facts and a 12-month payments chart; left-side navigation (sidebar on large screens, ☰ drawer on phones). Speed: API remembers org status and org claims for 60 s; both apps show the last copy of a page instantly and refresh it in the background.
- Full tenant form (P1-OCC-01, P2-RNT-04, 2026-12-05): admin Add/Edit occupant now has date of birth, gender, occupation, permanent address, police verification (station, reference, status, verified on) and document uploads (Aadhaar, PAN, passport, photo, signature, police verification, agreement); uploading an Aadhaar photo fills the form from its QR code (ADR-027). Tenant profile opens from the Occupants page with a documents folder (open, download, approve, reject, upload). Resident app profile gains the same fields, "Fill from Aadhaar" and passport / police verification uploads. Migration 0014 + pgTAP 0014.
- `CLAUDE.md` — instructions for AI agents working in the repo.
- `plans/task.md` — live task board, starting with milestone M0.
- `docs/PRD.md` — Phases 1–3, about 130 requirements with IDs, priorities and acceptance criteria.
- `docs/architecture.md`, `docs/database.md`, `docs/uiux.md` — built from the System Design.
- `docs/decisions.md` — ADR-001 to ADR-016.
- `docs/ponytail.md` — engineering rules and PR checklist.
- `docs/source/` — original System Design (`.docx`, Markdown export, architecture diagram).

### Changed
- Frontend: Next.js / React Native → Flutter (ADR-008).
- OTP/SMS: MSG91 → Twilio (ADR-010).
- Background jobs: JobRunr → Supabase Cron + Queues; migrations: Flyway → Supabase CLI (ADR-013, ADR-014).
- File storage set to Cloudflare R2 (ADR-015).

### Fixed
- JWT business-role claim renamed from `role` to `app_role` so Supabase's own `role` claim keeps working for the Data API and Realtime (ADR-016; differs from System Design §2 and §4).
- Monthly-invoice unique index matches the System Design (`where kind = 'MONTHLY'`), so `on conflict` works during generation.

---

## Milestone tracker

| Milestone | Scope (PRD §12) | Length | Status |
|---|---|---|---|
| M0 – Foundations | Repos, Supabase, auth, skeletons, CI/CD, R2 | 2 weeks | ⬜ |
| M1 – Phase 1 core | PROP, OCC, BILL, PAY offline, EXP, CMP | 6 weeks | ⬜ |
| M2 – Phase 1 complete | Razorpay, NOT, RPT, SET, OPS → pilots | 4 weeks | ⬜ |
| M3 – Phase 2 | Resident app | 8 weeks | ⬜ |
| M4 – Phase 3 | Guard app + operations | 10 weeks | ⬜ |

Legend: ✅ done · ⏳ in progress · ⬜ not started.
