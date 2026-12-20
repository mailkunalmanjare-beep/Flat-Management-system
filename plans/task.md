# Task board

> **Living doc — the single source of "what's next".** Update it in every PR.
> Status: `[ ]` todo · `[~]` in progress (add date + who) · `[x]` done (add date) · `[!]` blocked (add reason).
> Work top to bottom inside the current milestone. Each task names its PRD ID; tasks without one are setup work.
>
> Current milestone: **M0 – Foundations** · Last updated: 2026-12-03

---

## Now — M0 Foundations (2 weeks)

### Accounts & services (owner does these; agents cannot)
- [ ] Create Supabase projects: `flatapp-staging`, `flatapp-prod` (region: Mumbai, ap-south-1); enable Pro on prod
- [x] File storage bucket — 2026-12-05: Supabase Storage bucket `files` instead of Cloudflare R2 (owner decision, ADR-024; migration 0008)
- [ ] Twilio account: Verify service (OTP) + Messaging service; start India DLT registration for sender ID and templates
- [ ] Razorpay account in test mode; enable Route
- [ ] Meta WhatsApp Cloud API app + phone number; submit first templates
- [ ] Firebase project (Hosting + Cloud Messaging)
- [ ] SMTP provider (Resend or Amazon SES) with verified sending domain
- [ ] Sentry projects: backend, admin_web
- [ ] GitHub repo with `main` protected; secrets added to GitHub Actions

### Repository
- [~] Create repo layout: `docs/`, `plans/`, `supabase/`, `backend/`, `frontend/` (architecture.md §13) — 2026-12-03: `backend/`, `frontend/` created; `supabase/` comes with `supabase init`
- [x] Add `.gitignore`, `.env.example` (all variables from architecture.md / System Design §13, no values) — 2026-12-03; `git init` on `main`
- [ ] Owner: install Docker Desktop and Supabase CLI (`scoop install supabase`) — blocks `supabase init` and backend tests

### Database (supabase/)
- [x] `supabase init` — 2026-12-05 (`supabase/config.jsonc`, token hook registered for the local stack); enable extensions: pgcrypto, pg_trgm, pg_cron, pgmq, supabase_vault, pgtap
- [~] (written 2026-12-03, not yet applied — needs CLI + Docker) Migration 0001 platform & auth: plans, plan_features, organizations, users, org_settings, number_sequences, `next_number()`, `set_updated_at()`, `auth_org()`, `auth_role()` (reads `app_role`)
- [~] `custom_access_token_hook` adding `org_id`, `app_role`, `user_id` (ADR-016) — function in 0001 (2026-12-03); register it in `config.toml` after `supabase init` and in Dashboard → Auth → Hooks
- [x] Seed: plans in migration 0001b; demo org/property/flats in `supabase/seed.sql` (local/CI only) — 2026-12-05; test users: sign up locally
- [~] pgTAP: users/org isolation; app roles cannot write — `supabase/tests/database/0001_platform_auth.test.sql` written 2026-12-03, not yet run

### Auth (P1-AUTH-01..07)
- [ ] Supabase Auth: email confirmations on, custom SMTP, redirect URLs (admin web), password policy, MFA (TOTP) enabled
- [~] Spring: OAuth2 resource server with Supabase JWKS; map `app_role` → authorities (done 2026-12-03, `config/SecurityConfig`); `TenantContext` + Hibernate `@Filter` still open (needs first entity)
- [x] `POST /api/v1/onboarding` (creates org, OWNER_ADMIN user, settings, Free plan) — P1-AUTH-04 — 2026-12-03 (`AccountControllerTests`; not yet run against a real DB)
- [ ] Onboarding step "first property" — P1-AUTH-04, needs migration 0002 + property module
- [x] `GET/PUT /api/v1/me` (name, phone) — P1-AUTH-05 — 2026-12-03
- [ ] Profile photo (needs `file` module) and profile screen in admin_web — P1-AUTH-05

### Backend skeleton (backend/)
- [x] Spring Boot 4.2 + Java 21 + Maven project with Spring Modulith (ADR-018) — 2026-12-03
- [x] Phase 1 modules from architecture.md §7 as packages (`package-info.java`) — 2026-12-03; P2/P3 modules added when their phase starts
- [x] `SecurityConfig`: public `/actuator/health`, `/v3/api-docs`, `/swagger-ui/**`; everything else needs a JWT; stateless, `app_role` → `ROLE_*` — 2026-12-03 (`SecurityConfigTests`)
- [x] `common`: ApiError `{code,message,field,traceId}` + `ApiException` + global handler, PageResponse — 2026-12-03 (`ApiExceptionHandlerTests`)
- [ ] `common`: BaseEntity — with the first entity (migration 0001); standard columns differ per table (database.md), so only shared ones go in it
- [x] `common`: Idempotency-Key handling — 2026-12-04: unique column `payments.idempotency_key` (ADR-023)
- [~] `config`: CORS done 2026-12-03 (`CORS_ALLOWED_ORIGINS`); OpenAPI/Sentry/Actuator work from properties — check once the app runs against a DB
- [x] `file`: Supabase Storage signed URLs (ADR-024, AWS SDK removed); `POST /files/upload-url`, `GET /files/download-url` — 2026-12-04 (`FileServiceTests`)
- [x] `queue`: pgmq consumer (read vt 60 s, batch 20, delete on success, DLQ after 5) — 2026-12-04 (`QueueService`, Super Admin retry)
- [ ] Testcontainers base test with Supabase Postgres image + migrations applied
- [x] Modulith verification test (`ModularityTests`) — 2026-12-03

### Frontend skeleton (frontend/)
- [x] Pub workspace (ADR-020, replaces Melos): `apps/admin_web`, `packages/core`, `packages/ui_kit` — 2026-12-03
- [x] `core`: Supabase init, `AppSession` auth state, go_router guards (`redirectFor`), dio + token interceptor (refresh on 401) — 2026-12-03
- [ ] `api_client`: generation from Spring OpenAPI
- [~] `ui_kit`: tokens + theme, AppCard, AuthLayout, ErrorBanner done 2026-12-03; AppShell, StatusChip, MoneyText, DataTablePage, EmptyState with their first screens; Poppins/Noto fonts as assets
- [x] admin_web: Sign up, Check email, Login, Forgot/Reset password, Onboarding (org + invoice details), Home placeholder — 2026-12-03 (`rules_test.dart`; not yet tried against live Supabase)
- [ ] Before M3/M4 (ADR-019): spike installable PWA (manifest, service worker, FCM web push incl. iPhone Home-screen) and guard offline outbox on a low-end Android phone in Chrome (24 h target)

### CI/CD
- [ ] Database PR: Supabase Branching preview + pgTAP
- [ ] Backend PR: tests + build; main → Docker → staging (Railway/Render)
- [ ] admin_web: build → Firebase Hosting preview channel per PR; live on main

**M0 exit criteria:** an owner can sign up, verify email and finish onboarding on staging; the JWT carries `org_id` + `app_role`; CI is green.

---

## Next — M1 Phase 1 core (6 weeks)

- [x] Google sign-in — P1-AUTH-08 — 2026-12-03: button on login + signup (ADR-022). Google OAuth client created; Supabase Google provider enabled, Site URL + redirect `http://localhost:5000/**` set; button reaches Google sign-in. 2026-12-04: round trip verified (Google user created, back on the site). Open: add the production origin when hosted.
- [x] Properties & blocks — P1-PROP-01..03 — 2026-12-04: migration 0002a, `property` module writes (`/properties`, `/properties/{id}/blocks`), admin_web Properties grid + dialog; reads via Data API. Not yet run against Supabase. Open: property limit per plan (PRD says "limit by plan" but plans have no property limit → ask), photo (needs `file`)
- [~] Flats CRUD, grid, flat detail — P1-PROP-04..06, P1-PROP-08 — 2026-12-03: flat detail page (Overview: header, property/block, type/floor/area, edit/archive) at `/flats/:id`; tiles open it. 2026-12-04: create/edit/archive, unique number, plan flat limit, VACANT/MAINTENANCE by admin, grid with block filter + StatusChip. Open: dues colours on tiles (needs invoices), table view toggle, flat detail page (P1-PROP-08), "active lease blocks archive" check against `leases`
- [x] Flats Excel import — P1-PROP-07 — 2026-12-03: `POST /properties/{id}/flats/import` (POI, ADR-021), public template download, missing blocks created, bad rows skipped and listed with row number + reason; import dialog on the property page. Not yet run against Supabase; 500-row timing not measured.
- [x] Add a building's flats at once + building view — P1-PROP-09 — 2026-12-07: `POST /properties/{id}/flats/bulk` (≤ 300 flats, one transaction, plan limit, JDBC batches of 50), Add flats dialog and floor-by-floor building view on the property page. Tests: PropertyServiceTests, PropertyControllerTests, add_flats_test ✓
- [x] Rename / delete blocks, edit / delete flats from the property page, simpler Add flats — P1-PROP-03, 04, 09 — 2026-12-07: `PUT/DELETE /blocks/{id}` (delete only when empty), ⋮ menus in the building view, Add flats = one row of type counters for every floor + preview + per-floor override. Tests: PropertyServiceTests (13), PropertyControllerTests (8), admin tests (20) ✓
- [x] Fix: edit / delete did nothing in the browser (204 crash in `ApiClient`); block delete takes its flats — 2026-12-08. Tests: api_client_test (3), PropertyServiceTests (14) ✓
- [x] White-label branding (brand name + logo instead of FlatDesk: admin, resident app, PDFs, Razorpay) — P1-SET-05 — 2026-12-08. Migration 0018 must be applied to prod **before** the API deploy (ddl-auto=validate). Tests: BrandingTests, PdfTests, app_shell_layout_test ✓
- [x] Resident sign-in with full name + mobile + 4-digit PIN; no Google / email / SMS code for residents — P2-RES-01/02/04/05, ADR-033 — 2026-12-08. Migration 0019 and the one-off start-fresh SQL must run on prod before the API deploy; Render needs RESIDENT_LOGIN_SECRET. Tests: InviteRulesTests, ResidentLoginControllerTests, login_screen_test, invite_pin_test ✓
- [ ] "Manage blocks" in the property page's More menu; Delete block for flats without a block — P1-PROP-03
- [~] Occupants & documents — P1-OCC-01, P1-OCC-04 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Leases & deposits — P1-OCC-02, 03, 05, 07 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Flat charges & billing settings — P1-BILL-01, 02 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Invoice generation (Cron → queue → Spring), pro-rating, numbering — P1-BILL-03, 04, 06, 11 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Ad hoc invoices, cancel, invoice PDF — P1-BILL-05, 09, 10 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Overdue + late fee SQL function + Cron — P1-BILL-07, 08 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Offline payments, receipts, reversals — P1-PAY-01..03, 06..08 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Move-out & settlement — P1-OCC-06 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Expenses — P1-EXP-01..03 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Complaints — P1-CMP-01..04 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB

## Later — M2 Phase 1 complete (4 weeks)

- [~] Razorpay payment links + webhook + nightly reconciliation — P1-PAY-04, 05 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Notices, SMS/WhatsApp, reminders, message log, quotas — P1-NOT-01..06 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Dashboard (materialized views + Cron refresh) & reports — P1-RPT-01..04 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [~] Settings, subscription, audit log — P1-SET-01..04 — 2026-12-04: backend + admin_web built, unit tests green; not yet run against the hosted DB
- [x] Super Admin — P1-OPS-01..08 — 2026-12-09: separate operator website `flatapp-ops` (ADR-041), dashboard, organization detail, user support, announcements; migration 0022 on prod
- [x] Owner invites — P1-OPS-09 — 2026-12-09: live (API, admin, ops); invite emails need Gmail SMTP in Supabase + Site URL set to the admin site
- [x] Police verification — P2-RNT-10, P1-ADM-12, P1-OPS-10 — 2026-12-09: live (migration 0024, API, resident, admin, ops)
- [x] Rent agreement — P1-ADM-13, P2-RNT-11, P1-OPS-11 — 2026-12-12: live (migration 0025, API, admin, resident, ops); still to try once signed in with real uploads
- [ ] pgTAP tests 0003, 0011 and 0015 insert leases without `due_day` / `grace_days` (NOT NULL since migration 0015): fix them
- [x] First operator created 2026-12-09 (`supabase/oneoff/20261209_first_super_admin.sh`); authenticator step removed at the owner's request (ADR-041 amendment)
- [ ] Follow-ups found 2026-12-04: self-serve plan upgrade (P1-SET-03 via Razorpay subscriptions); TOTP enrolment screen (P1-AUTH-06); flats grid dues colours + table view (P1-PROP-06); lists past 300 rows need paging; Testcontainers integration tests for billing/payment flows
- [ ] Pilot with 5 owners for one full billing cycle

## M3 Phase 2 — resident app

- [x] Resident app built — P2-RES, P2-RBL, P2-RCM, P2-RNT, P2-ADM — 2026-12-05: migrations 0011–0012 + pgTAP 0011 (19 ✓) on dev; Spring `resident` module + ResidentFlowDevDbTests (invite → join → complaint → lease request → delete) ✓; `apps/resident_app` (EN/HI/MR) + admin Resident app page; analyze clean, tests ✓. ADR-026 (Google/email sign-in instead of phone OTP for now).
- [x] Tenant profile & KYC — P2-RNT-04, P2-ADM-03 — 2026-12-05: migration 0013 + pgTAP ✓, ResidentFlowDevDbTests ✓, both apps analyze/tests ✓
- [x] Full tenant form + documents folder + Aadhaar QR auto-fill — P1-OCC-01, P2-RNT-04 — 2026-12-05: migration 0014 + pgTAP ✓, AadhaarQrTests (text + image) ✓, ResidentFlowDevDbTests ✓, both apps analyze/tests ✓. ADR-027.
- [ ] Aadhaar auto-fill from e-Aadhaar PDFs (today photos only) — add when owners ask; needs a PDF renderer (ADR)
- [x] Resident dashboard + left navigation + speed (page cache, 60 s org/claims cache) — P2-RBL-01 — 2026-12-05: both apps analyze/tests ✓ (dashboard money test)
- [ ] Speed: move the Supabase project to Mumbai (ap-south-1) — every query is ~300 ms from India today; owner to create the project
- [x] Hosting (ADR-028) — 2026-12-06: admin website https://flatapp-admin-three.vercel.app (Vercel), API https://flatapp-api.onrender.com (Render, Docker, Singapore, free plan) — health UP, CORS for the Vercel site, DB via Supabase session pooler aws-0-ap-southeast-2
- [ ] Owner: add `https://flatapp-admin-three.vercel.app/**` to Supabase Auth redirect URLs (Google sign-in on the live site)
- [ ] Speed: Supabase project is in Sydney (ap-southeast-2) — move to Mumbai (ap-south-1) for ~10× faster queries from India
- [ ] Owner: add `http://localhost:5001/**` to Supabase Auth → URL Configuration → Redirect URLs, then do one live run: invite from the admin site → sign in on the resident app with that Google account → see bills
- [x] ADR-047 deployed 2026-12-18: API (Render), owner and operator websites; app 1.0.0+4 built for Google Play
- [ ] Phone OTP sign-in (P2-RES-02): enable Twilio in Supabase Auth → Phone; invite SMS (P2-RES-01) goes out with the same keys
- [ ] FCM web push (P2-RNT-02): Firebase project keys, `device_tokens` table, service worker
- [ ] Razorpay keys for live Checkout (P2-RBL-03)
- [x] Rent onboarding, first bill, deposit online, Add charge, resident "To pay" + monthly record, owner monthly view — P1-OCC-01/02, P1-BILL-01/03/05, P2-RBL-01/03 — 2026-12-07: backend unit tests ✓ (InvoiceStatusTests, firstBillPeriods, RazorpayTests, Modularity), ui_kit tracker tests ✓, admin tests ✓ (12), both apps analyze ✓. Not run: OnboardingLocalDbTests + pgTAP 0015 (need a local DB: Docker missing), migration 0017 not applied, browser flow with Razorpay test keys
- [ ] Apply migration 0017 + run pgTAP 0015 and OnboardingLocalDbTests on a non-production database (needs Docker / `supabase start`, or a staging project)
- [ ] End-to-end in Razorpay test mode on staging: add occupant → resident sees bill → pays → Paid both sides → owner adds charge → resident pays (needs staging + rzp_test keys)
- [ ] Bills page: hide per-bill Pay now when the owner has no Razorpay (today it shows the message on tap; the dashboard already hides it)
- [ ] Hindi + Marathi for the admin website (only the resident app is translated)
- [x] 2026-12-07 Resident web matched to `frontend/updated resident ui` (P2-RES/RBL/RNT): shell, dashboard, Pay + Receipt pages, receipts ZIP, lease extras
- [ ] Notice categories (General / Maintenance / Meeting / Billing chip + filter, RWNotices): needs a migration on the hosted DB
- [ ] Complaint number (CMP-0231) and assigned worker card on resident Complaints (design shows them; no column / staff table yet)
- [ ] Lease notice period and agreement-signed date (design shows them; not in `leases`)

## Android app — roomsOne (one app for owners and tenants, `in.roomsone.app`)

- [x] 2026-12-15 Phase 0: missing lease fixed on the admin website, deployed
- [~] 2026-12-15 Phase 1: foundation (MOB-01, MOB-02): `frontend/apps/mobile_app`, phone versions of the browser-only helpers, ADR-045
  - [x] 2026-12-15 `in.roomsone.app://login-callback` added to Supabase → Auth → Redirect URLs
  - [ ] Real sign-in on a phone (owner with Google and with email, tenant)
- [~] 2026-12-15 Phase 2 (MOB-03): phone design, tenant side: code, tests and APK 1 done; owner tries it on their phone
  - [x] 2026-12-15 Committed, pushed, websites deployed
- [~] 2026-12-15 Phase 3 (MOB-03): phone design, owner side: all screens (3a + 3b together), tests and APK 3 (`roomsOne-phase3.apk`) done; not deployed yet; owner tries it on their phone
- [~] 2026-12-15 Login page: Google or mobile number only (P1-AUTH-03, ADR-046): built, APK `roomsOne-phase3-login.apk`
  - [ ] Owner signs in with their owner account in the app **before** the website is deployed (else email-only owners are locked out)
- [ ] Phase 4: push notifications (`device_tokens` migration, FCM)
- [x] 2026-12-15 Upload key, signed bundle 1.0.0 (2) for the internal test (MOB-05); the owner uploads it and backs up `D:/dev/keys`
- [ ] Phase 5: public release on Google Play; privacy policy link under More
  - [x] 2026-12-16 Privacy policy live at https://flatapp-resident.vercel.app/privacy.html (`resident_app/web/privacy.html`)
  - [ ] Link to the privacy policy under More, for tenants and owners
  - [ ] Delete account for owners in the app (today only tenants have it; Google Play asks for it when an account can be created in the app)
- [ ] iOS: own plan (needs a Mac or cloud build + Apple developer account)

## Light bills and tenant passwords (2026-12-20)

- [x] Light bills: stickers, meter photo, units × price, bill — P3-OPR-06, ADR-049
- [x] Tenant login ID + password, Share login, New password — P2-RES-01/02/04, ADR-050
- [x] Call button on computers
- [x] 2026-12-20 Put live: migration 0029, functions, owner + tenant websites
- [ ] Owner sets `OPENAI_API_KEY` in Supabase → Edge Functions → Secrets; then try real meter photos and tune the prompt or model
- [ ] After going live: new password for tenants invited before

## Backlog — M4 Phase 3

See PRD §8 (P3-*).

---

## Blocked / waiting

| Task | Waiting on | Since |
|---|---|---|
| Apply migrations 0001–0007 to the hosted dev project, register the token hook, run pgTAP | Owner: `DB_PASSWORD` in `.env` | 2026-12-04 |
| SMS / WhatsApp / online payments live | Owner: Twilio, WhatsApp, Razorpay keys in `.env` | 2026-12-04 |

## Done log

| Date | Task | PR |
|---|---|---|
| 2026-12-02 | Planning docs: PRD, architecture, database, uiux, decisions, changelog, ponytail, CLAUDE.md | — |
