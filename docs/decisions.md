# Decisions (ADR log)

> **Living doc.** Add a new entry whenever a choice is made that someone would later ask "why did we do this?" — a library, a service, a data model, a trade-off. Never edit an old decision's text; if it changes, add a new entry that **supersedes** it and set the old one's status to `Superseded by ADR-NNN`.
>
> Template at the bottom. Newest first in the index; full entries below in number order.

## Index

| ADR | Title | Status | Date |
|---|---|---|---|
| 022 | Google sign-in for owners (Supabase provider) | Accepted | 2026-12-03 |
| 021 | Apache POI for Excel; package:web for browser file pick and links | Accepted | 2026-12-03 |
| 020 | Dart pub workspace instead of Melos; no Riverpod yet | Accepted (changes the tooling in ADR-008) | 2026-12-03 |
| 019 | Resident and guard apps as Flutter Web (installable), not Android | Accepted (supersedes ADR-001; mobile part of ADR-008) | 2026-12-03 |
| 018 | Spring Boot 4.2 + Maven for the backend | Accepted (supersedes version in ADR-006) | 2026-12-03 |
| 017 | "Soft Blue v1" visual theme for website version 1 | Accepted | 2026-12-02 |
| 016 | Business role goes in JWT claim `app_role`, not `role` | Accepted (corrects System Design §4) | 2026-12-02 |
| 015 | Cloudflare R2 for file storage (not Supabase Storage) | Accepted (open for review) | 2026-12-02 |
| 014 | Supabase CLI migrations instead of Flyway | Accepted | 2026-12-02 |
| 013 | Supabase Cron + Queues instead of JobRunr | Accepted | 2026-12-02 |
| 012 | Apps read simple lists directly from Supabase Data API | Accepted | 2026-12-02 |
| 011 | Supabase Vault for per-organization secrets | Accepted | 2026-12-02 |
| 010 | Twilio for OTP and SMS | Superseded by ADR-031 | 2026-12-01 |
| 009 | Email + password for admins, phone OTP for residents/guards | Changed by ADR-046 (owners) | 2026-12-01 |
| 008 | Flutter for admin website and Android apps | Accepted; apps part superseded by ADR-019 | 2026-12-01 |
| 007 | Supabase for database, auth and realtime | Accepted | 2026-12-01 |
| 006 | Spring Boot as the backend | Accepted; version superseded by ADR-018 | 2026-12-01 |
| 005 | Shared database, `org_id` tenancy, RLS + backend filter | Accepted | 2026-12-01 |
| 004 | Modular monolith, not microservices | Accepted | 2026-12-01 |
| 003 | Per-flat-per-month SaaS pricing in 4 plans | Accepted | 2026-12-01 |
| 002 | Phase 1 = admin-only web panel for flat owners | Accepted | 2026-12-01 |
| 001 | Android first; iOS out of scope | Superseded by ADR-019 | 2026-12-01 |

---

### ADR-001 — Android first; iOS out of scope
- **Context:** Target users (Indian tenants, guards) are mostly on Android; iOS needs an Apple developer account and a Mac.
- **Decision:** Ship Android apps only in Phases 2–3.
- **Consequences:** Same Flutter code can build iOS later; avoid Android-only plugins where an iOS alternative exists.

### ADR-002 — Phase 1 = admin-only web panel for flat owners
- **Context:** Owners pay; residents and guards add value only once owners' data is in the system.
- **Decision:** Phase 1 is the owner's admin website; owner enters all data. Residents get the app in Phase 2, guards in Phase 3.
- **Consequences:** Phase 1 residents receive SMS/WhatsApp only. Customers assumed to be individual owners/landlords, not society committees (revisit if that changes).

### ADR-003 — Per-flat-per-month pricing in 4 plans
- **Decision:** Free (≤ 25 flats), Basic ₹9, Pro ₹19, Premium ₹29 per flat/month; Enterprise later. 14-day Pro trial.
- **Consequences:** Backend must enforce flat limits and feature flags (`plan_features`, `@RequiresFeature`). Prices to be validated with pilots.

### ADR-004 — Modular monolith
- **Context:** 2–3 developers; microservices would multiply deployments and failure modes.
- **Decision:** One Spring Boot app with Spring Modulith module boundaries.
- **Consequences:** Can split a module (e.g. notification worker) later if load requires it.

### ADR-005 — Shared database tenancy
- **Decision:** One database; `org_id` on every business table; RLS on every table; Spring adds a Hibernate tenant filter because its DB role bypasses RLS.
- **Consequences:** Every new table needs `org_id`, RLS policies and a pgTAP isolation test. Enterprise clients can get a dedicated Supabase project later.

### ADR-006 — Spring Boot backend
- **Context:** Team preference for Java; money logic needs strong typing, transactions and tests.
- **Decision:** Java 21 + Spring Boot 3.x.
- **Alternatives:** Node/NestJS (faster to start), Rust (too slow to build, hard to hire), Supabase-only with Edge Functions (weaker for complex billing).
- **Consequences:** ~512 MB–1 GB RAM per instance.

### ADR-007 — Supabase for database, auth and realtime
- **Decision:** Supabase Postgres (Mumbai), Supabase Auth, Supabase Realtime.
- **Consequences:** Spring validates Supabase JWTs (JWKS); roles come from `public.users` via Custom Access Token Hook.

### ADR-008 — Flutter for all frontends
- **Decision:** Flutter Web for the admin website; Flutter Android for resident and guard apps; one Melos monorepo.
- **Consequences:** Admin website has a 2–4 MB first load (fine for a logged-in tool); SEO landing page built separately as static HTML.

### ADR-009 — Sign-in methods
- **Decision:** Admins/sub-admins: email + password (custom SMTP, because Supabase's built-in mailer is rate-limited). Residents/guards: phone OTP. Super Admin: + TOTP.

### ADR-010 — Twilio for OTP and SMS (superseded by ADR-031)
- **Decision:** Twilio Verify as Supabase's phone provider; Twilio Messaging for reminders and invites. Replaces MSG91.
- **Consequences:** India DLT registration required for SMS templates; higher per-SMS cost than local providers — move reminders to WhatsApp as volume grows.

### ADR-011 — Supabase Vault for per-org secrets
- **Decision:** Store owners' own Razorpay keys (and any per-org tokens) in Vault; `org_settings` holds only the secret id.

### ADR-012 — Apps read simple lists from Supabase Data API
- **Context:** "Use Supabase as much as possible"; many screens are read-only lists.
- **Decision:** Apps read notices, notifications, own invoices/payments/complaints, dashboard views and guard caches directly under RLS. All writes stay in Spring.
- **Consequences:** RLS must be correct on every table (pgTAP tests mandatory). Two read paths to maintain.

### ADR-013 — Supabase Cron + Queues instead of JobRunr
- **Decision:** pg_cron fires schedules; pure-SQL jobs run in the DB; outside-service work goes to pgmq queues consumed by Spring (vt 60 s, 5 retries, DLQ).
- **Consequences:** No scheduler or Redis in Spring; cron times written in UTC.

### ADR-014 — Supabase CLI migrations instead of Flyway
- **Decision:** Schema, RLS, functions, cron and seed in `supabase/migrations`; Hibernate `ddl-auto=validate`; preview databases via Supabase Branching.

### ADR-015 — Cloudflare R2 for files
- **Context:** User chose R2; Supabase Storage would keep everything on Supabase.
- **Decision:** R2 with presigned URLs issued by Spring; DB stores object keys.
- **Why:** No download (egress) fees for receipts, PDFs and gate photos.
- **Open:** Revisit before Phase 1 go-live; switching to Supabase Storage only changes the `file` module.

### ADR-016 — Business role in JWT claim `app_role`
- **Date:** 2026-12-02 · **Status:** Accepted
- **Context:** The System Design (§2, §4) says the Custom Access Token Hook adds `org_id`, `role` and `user_id`. In Supabase the standard `role` claim (`authenticated`) is what the Data API and Realtime use to switch to the Postgres role; overwriting it with `OWNER_ADMIN` would break every direct read.
- **Decision:** The hook adds `org_id`, `app_role` and `user_id`; it never changes `role`. SQL helper `auth_role()` reads `app_role`; Spring maps `app_role` to authorities.
- **Consequences:** All docs use `app_role`. The original design in `docs/source/` is left unchanged as the historical source.

### ADR-017 — "Soft Blue v1" visual theme
- **Date:** 2026-12-02 · **Status:** Accepted
- **Context:** The owner chose a reference design (soft blue, card-based smart-home style UI) for version 1 of the website.
- **Decision:** Pale blue-grey page, white radius-24 cards with soft blue shadows, one solid-blue highlight per group, line icons in pale-blue tiles, Poppins + Noto Sans Devanagari. Tokens and components in `uiux.md` §1–§5.
- **Alternatives:** Earlier flat Material look (previous `uiux.md` tokens).
- **Consequences:** `ui_kit` builds a custom `ThemeData` + `ThemeExtension`; fonts bundled as assets; no new packages. Status colours kept separate from the brand blue so money states stay readable.

### ADR-018 — Spring Boot 4.2 + Maven
- **Date:** 2026-12-03 · **Status:** Accepted (supersedes the "Spring Boot 3.x" version in ADR-006; Spring Boot itself stays)
- **Context:** Spring Initializr no longer offers Boot 3.x. The owner asked for Maven, Java 21 and `application.properties`.
- **Decision:** Spring Boot 4.2.0, Maven wrapper (`mvnw`), Java 21, Spring Modulith 2.2.0, properties config with env variables. Libraries: web MVC, security + OAuth2 resource server, data JPA, validation, actuator, PostgreSQL driver, Modulith core/actuator, configuration processor, Testcontainers; plus springdoc-openapi 3.2.1, AWS SDK `s3` 2.59.16 (R2), Sentry 8.67.0 (`sentry-spring-boot-4-starter`).
- **Alternatives:** Gradle (old plan); Boot 3.5 by hand (end of open-source support soon); `spring-modulith-starter-jpa` dropped — its event table would need a migration, add it with one when module events must be persisted.
- **Consequences:** Commands are `./mvnw test` / `./mvnw spring-boot:run`. Tests use Testcontainers, so Docker is needed locally and in CI.

### ADR-019 — All three apps on Flutter Web
- **Date:** 2026-12-03 · **Status:** Accepted (supersedes ADR-001 and the "Flutter Android" part of ADR-008)
- **Context:** The owner decided that the resident app (P2) and guard app (P3) run as Flutter Web, like the admin website.
- **Decision:** `resident_app` and `guard_app` are Flutter Web apps hosted on Firebase Hosting, installable from the browser ("Add to Home screen", PWA manifest + service worker). No Play Store release. Same Melos monorepo.
- **Alternatives:** Flutter Android apps on the Play Store (ADR-001/008).
- **Consequences:**
  - Works on Android and iPhone browsers with one build; no store review; updates go live on deploy.
  - Invites (P2-RES-01) send the app's web link, not a Play Store link.
  - Push: FCM web push. On iPhone it works only after the app is added to the Home screen (iOS 16.4+); SMS/WhatsApp stay the fallback.
  - Payments: Razorpay web Checkout / Payment Links instead of `razorpay_flutter`.
  - Guard offline (P3-GRD-12): service worker caches the app; the outbox uses drift's web (SQLite-WASM) storage. Browsers can clear storage, so the app requests persistent storage and syncs as soon as it is online — **verify the 24-hour offline target on a low-end Android phone in Chrome before M4**.
  - Camera (visitor photos) through the browser camera; SOS siren needs the app open (no background audio on web).
  - Android-only plugins are not allowed; every Flutter package must support web.

### ADR-020 — Pub workspace instead of Melos; plain ChangeNotifier instead of Riverpod
- **Date:** 2026-12-03 · **Status:** Accepted
- **Context:** The System Design named Melos for the Flutter monorepo and `flutter_riverpod` for state. Dart 3.6+ has native pub workspaces; the first screens only need "who is signed in and onboarded".
- **Decision:** `frontend/pubspec.yaml` is a pub workspace (one lockfile, one `flutter pub get`). Auth state is `AppSession` (a `ChangeNotifier`) used as go_router's `refreshListenable`. Packages used: `supabase_flutter`, `dio`, `go_router`, `flutter_localizations` + `intl`.
- **Alternatives:** Melos (extra global tool, not needed for get/analyze/test); Riverpod now (no shared state yet that needs it).
- **Consequences:** Add Riverpod with its own ADR when screens share async state (lists + Realtime). Generated OpenAPI client (`api_client`) still open; `core/ApiClient` calls Spring directly until then. Web builds read only `frontend/.env.web` (public values), never the root `.env`.

### ADR-021 — Apache POI for Excel; `package:web` for browser file pick and links
- **Date:** 2026-12-03 · **Status:** Accepted
- **Context:** P1-PROP-07 imports flats from an Excel template with a row-by-row error report; later imports (meter readings) and report exports need Excel too. The admin website must pick a local file and open the template link.
- **Decision:** Backend adds `org.apache.poi:poi-ooxml` 5.4.1 (already named in architecture.md §5). `admin_web` depends directly on `web` 1.1.1 (Dart team package, already in the lockfile through supabase_flutter) for a hidden `<input type=file>` and `window.open`; a stub keeps VM unit tests compiling.
- **Alternatives:** CSV only (owners work in Excel; ruled out by the PRD wording); `file_picker` + `url_launcher` (two plugins for two small browser calls); parsing Excel in Flutter with `excel` (validation must run on the server anyway).
- **Consequences:** Import runs inside the request (≤ 1,000 rows, each in its own transaction, so bad rows are skipped and good rows stay). Move it to the `jobs` queue if files grow past a few thousand rows. The template download (`GET /api/v1/flats/import-template`) is public because it holds no data.

### ADR-022 — Google sign-in for owners
- **Date:** 2026-12-03 · **Status:** Accepted
- **Context:** The owner asked for Google authentication. Owners sign up with email + password today (P1-AUTH-01..03).
- **Decision:** Add Supabase Auth's Google provider next to email + password (P1-AUTH-08). The web app calls `signInWithOAuth(OAuthProvider.google)` from `supabase_flutter` (no new package) and returns to the site's origin. Google users have a verified email, so they skip the check-email step; onboarding still creates the org and asks the phone number. The JWT claims and the custom access token hook are unchanged.
- **Alternatives:** Google only (locks out owners without a Google account); `google_sign_in` package (extra plugin, not needed on web).
- **Consequences:** Owner task: create a Google OAuth client (Google Cloud Console → Credentials, type Web) with redirect URI `https://<project>.supabase.co/auth/v1/callback`, then paste its client ID + secret in Supabase → Authentication → Sign In / Providers → Google, and list each site origin under URL Configuration → Redirect URLs. Supabase links a Google login to an existing email account with the same verified address.

### ADR-023 — PDFs, idempotency storage and gateway clients for Phase 1 money flows
- **Date:** 2026-12-04 · **Status:** Accepted
- **Context:** Invoices, receipts, deposit settlements and reports need PDFs (P1-BILL-09, P1-PAY-03, P1-OCC-06, P1-RPT-04). Payments must be idempotent (CLAUDE.md rule 5); database.md did not say where the `Idempotency-Key` lives. Razorpay, Twilio and WhatsApp need HTTP clients.
- **Decision:** (1) Backend adds `com.github.librepdf:openpdf` **3.0.7** (LGPL/MPL; 4.x needs Java 25). PDFs are built on request from the database, not stored in R2: they always match the current invoice/payment and need no regeneration job (`invoices.pdf_key` stays unused). (2) The idempotency key is a column `payments.idempotency_key` with a unique index `(org_id, idempotency_key)`; online payments are idempotent on `gateway_payment_id`. (3) Razorpay, Twilio and the WhatsApp Cloud API are called with `java.net.http.HttpClient` + Jackson — no vendor SDKs.
- **Alternatives:** iText (AGPL); a headless-browser HTML→PDF service (heavy); a shared `idempotency_keys` table (only one endpoint needs it today); Razorpay/Twilio Java SDKs (three more dependency trees for ~6 REST calls).
- **Consequences:** A PDF costs a few ms of CPU per download; store it in R2 if downloads ever dominate. A second idempotent endpoint gets its own unique column (or the shared table then, with an ADR). The WhatsApp sender uses one approved utility template `flatapp_message` until per-message templates are approved.

### ADR-024 — Supabase Storage instead of Cloudflare R2
- **Date:** 2026-12-05 · **Status:** Accepted (owner decision) · Replaces the R2 parts of the stack (CLAUDE.md rule 8, architecture §11)
- **Context:** The owner asked to keep everything in Supabase and not use Cloudflare R2 (PRD open question 3).
- **Decision:** One private bucket `files` (migration 0008: 10 MB, PDF/JPG/PNG). Spring signs upload URLs (`POST /storage/v1/object/upload/sign`) and 15-minute download URLs (`POST /storage/v1/object/sign`) with the Supabase secret key through the JDK HTTP client; apps PUT/GET directly. No `storage.objects` policies for app users, so files are reachable only through Spring-issued URLs. Keys keep the layout `{kind}/{org_id}/{uuid}.{ext}`. The AWS SDK dependency is removed.
- **Alternatives:** Cloudflare R2 (zero egress fees, but one more vendor and keys); Supabase Storage through its S3 endpoint with the AWS SDK (keeps a heavy SDK for two calls).
- **Consequences:** One vendor fewer and no extra keys. Storage size and egress count against the Supabase plan (Pro: 100 GB storage, 250 GB egress, then pay as you go) — revisit R2 if monthly egress passes that. Public assets (logos) also use signed URLs for now.

---

### ADR-025 — Org claims fall back to the users row
- **Date:** 2026-12-04 · **Status:** Accepted · Extends ADR-016
- **Context:** The Custom Access Token hook is switched on by hand in the Supabase dashboard. Until it is (and for a token issued before onboarding), the JWT has no org_id/app_role, so a freshly onboarded owner saw an empty dashboard and got 403 NOT_ONBOARDED from the API.
- **Decision:** A claim in the token always wins. Without one, `auth_org()` / `auth_role()` (migration 0009, security definer) and Spring (`SecurityConfig.withOrgClaims`) read the caller's own active `public.users` row, the same lookup the hook does.
- **Alternatives:** Require the hook (blocks every new environment until someone clicks it); a DB lookup on every request (wasted work once the hook is on).
- **Consequences:** Works with or without the hook; with the hook, no extra query. A role change still applies at once only after token refresh when the hook is on. pgTAP 0009 covers it.

### ADR-026 — Residents sign in with Google or email; invites match the verified email or phone
- **Date:** 2026-12-05 · **Status:** Accepted · Changes P2-RES-02 (phone OTP)
- **Context:** P2-RES-02 says phone OTP through Twilio. Twilio is not set up yet, and the owner asked for Supabase OAuth with Google. Supabase phone OTP can be switched on later without code changes.
- **Decision:** The resident app offers Google and an email sign-in link/code (Supabase Auth). The admin invites an occupant by email and/or phone (`resident_invites`); after any sign-in the app calls `POST /resident/join`, which links the user to every open, unexpired invite matching their verified email (case-insensitive) or phone (same org), creates the RESIDENT user, fills `user_flats` and sets `occupants.user_id`. Family members are invites with `relation = FAMILY` (no `family_members` table); the complaint rating is two columns on `complaints` (no `complaint_ratings`). "Push" is the in-app notification centre, filled by DB triggers, until FCM keys exist (`device_tokens` deferred). Paying uses the existing Razorpay Checkout order/verify (`payment_orders` not needed: the order notes carry org + invoice).
- **Alternatives:** A secret invite token in the link (one more secret; Supabase already verifies the email/phone); a separate family table (same shape as an invite).
- **Consequences:** A resident must sign in with the email or phone the owner typed. Phone OTP works as soon as Twilio is enabled in Supabase Auth. A resident of two organizations needs two logins (`users.org_id` is single). `http://localhost:5001/**` and the production resident URL must be in Supabase Auth → URL Configuration → Redirect URLs.

### ADR-027 — Aadhaar auto-fill reads the card's QR code on our server (ZXing)
- **Date:** 2026-12-05 · **Status:** Accepted · P1-OCC-01, P2-RNT-04
- **Context:** The owner wants the tenant form to fill itself when an Aadhaar card is uploaded. Options: OCR/AI on the printed text, or the QR code UIDAI prints on every Aadhaar card and e-Aadhaar.
- **Decision:** Spring reads the QR with `com.google.zxing:core` 3.5.3 (Apache-2.0, no transitive dependencies) at `POST /kyc/aadhaar-qr {fileKey}`: the image is fetched from Storage (own org only), the Secure QR (decimal → gzip → fields split by byte 255) or the old XML QR is parsed, and name, date of birth, gender, address and the **last 4 digits only** are returned. Nothing is stored by this call; the form saves as usual. PDFs are not read (photos only).
- **Alternatives:** AI/OCR service (sends Aadhaar images to a third party, DPDP Act concern, per-scan cost); browser-side QR decoding (a JS dependency in both apps, and slow on phones).
- **Consequences:** Works only when the QR is clear in the photo; otherwise the user types the details (clear error `AADHAAR_QR_NOT_FOUND`). The QR's digital signature is not verified, so auto-filled details are a convenience, not proof — the owner still reviews the document.

### ADR-028 — Hosting: admin website on Vercel, Spring API on Render (Docker)
- **Date:** 2026-12-06 · **Status:** Accepted
- **Context:** The owner wants the admin panel online on Vercel. Vercel serves static sites and serverless functions; it cannot run a long-lived Spring Boot server (Supabase Queues consumers, scheduled work).
- **Decision:** The Flutter admin build (`build/web`) is uploaded to Vercel with the Vercel CLI; `web/vercel.json` sends app paths to `index.html`. The API runs on Render from `backend/Dockerfile` via the `render.yaml` Blueprint (region Singapore, nearest to India; free plan to start). Secrets are typed into the Render dashboard only. The database connection uses Supabase's **session pooler** (IPv4) because the direct `db.<ref>.supabase.co` host is IPv6-only.
- **Alternatives:** Railway / Fly.io (no free plan / card needed); a VM (more to run).
- **Consequences:** The free Render plan sleeps after 15 min idle (first request ~30–50 s); the paid plan stays awake. The Vercel and Render URLs must be added to Supabase Auth redirect URLs and to `CORS_ALLOWED_ORIGINS`.

### ADR-030 — Rent is paid into the owner's own Razorpay account
- **Date:** 2026-12-06 · **Status:** Accepted (applies ADR-011; replaces the single platform Razorpay account from env)
- **Context:** Rent must reach the owner's (organization's) account, never the platform's. Options: (a) Razorpay Route: the platform account plus a linked account per owner and a transfer per payment; (b) each owner connects their own Razorpay keys. ADR-011 already chose (b): owners' keys in Supabase Vault.
- **Decision:** (b). Settings → Billing rules → "Online payments (Razorpay)": the owner pastes their key id, key secret and webhook secret. `PUT /settings/razorpay` (owner only) checks the keys against Razorpay, stores the key id in `org_settings.razorpay_key_id` and the two secrets as one Vault secret (JSON) whose id is `org_settings.razorpay_secret_id`, through server-only SQL functions `fn_set_razorpay_secret` / `fn_get_razorpay_secret`. Secrets are never returned. Every Razorpay call (links, orders, fetch, reconciliation) uses that org's keys. The webhook URL is per organization (`POST /api/v1/webhooks/razorpay/{orgId}`) and is verified with that org's webhook secret; a payment whose notes name another org is ignored. The env vars `RAZORPAY_KEY_ID/SECRET/WEBHOOK_SECRET` are no longer read. Owners without Razorpay: the resident app shows the owner's UPI ID with a `upi://pay` link; the bill stays unpaid until the owner records the payment (Record payment).
- **Alternatives:** Route (needs a platform Razorpay account with Route enabled and KYC of every owner as a linked account; platform holds money in transit; revisit for the PRD's "Route payouts" when the platform takes a fee); keys in an encrypted table column (Vault already exists for this).
- **Consequences:** Each owner completes Razorpay KYC and creates a webhook themselves (the Settings card shows the URL). Platform subscriptions (P1-SET-03) will need their own platform keys when built. No "pending UPI payment" row yet: add a resident "I paid" claim if owners ask for it.

### ADR-031 — SMS Gateway for Android for all SMS; Supabase "Send SMS" hook for phone sign-in
- **Date:** 2026-12-06 · **Status:** Accepted · supersedes ADR-010 (Twilio)
- **Context:** The owner wants SMS sent through the SMS Gateway for Android cloud server (an Android phone sends the texts) instead of Twilio, and residents and owners to sign in with a mobile number. Sign-in sessions come from Supabase Auth, which our API cannot create itself.
- **Decision:** (1) `notification.SmsGateway` is the only SMS sender: `POST ${SMS_GATEWAY_URL}` with HTTP Basic (`SMS_GATEWAY_USERNAME/PASSWORD`) and `{"phoneNumbers":["+E164"],"textMessage":{"text":…}}`, JDK HttpClient (no new dependency), timeout `SMS_GATEWAY_TIMEOUT_MS` (10000). Config is server-side only, has no defaults (missing → `NotConfigured`, never a fallback URL), the URL must be https (http only for loopback tests). A 2xx means *accepted* (state "Pending"), logged as SENT in `message_logs`, never "delivered". Wrong credentials fail at once; 5xx/429/timeouts retry through the queue. Logs carry only the gateway message id and masked phone; never the text, code, password or Authorization header. (2) Phone sign-in: Supabase Auth generates the 6-digit code, stores only its hash, enforces expiry, attempts, one-time use and its per-IP / per-user rate limits, and creates the session on `verifyOtp`. Its **Send SMS hook** calls `POST /api/v1/webhooks/supabase/send-sms`, verified with Standard Webhooks HMAC-SHA256 (`SUPABASE_SMS_HOOK_SECRET`, timestamp within 5 min); we add a per-phone guard (`OTP_RESEND_COOLDOWN_SECONDS` 60, `OTP_MAX_REQUESTS_PER_HOUR` 5) and send "Your FlatDesk verification code is NNNNNN." Errors return Supabase's `{"error":{"http_code","message"}}` with a generic message. Apps call only `supabase.auth.signInWithOtp(phone)` / `verifyOTP(type: sms)`.
- **Alternatives:** Our own OTP table + HMAC (OTP_HMAC_SECRET) in Spring — would verify the number but cannot start a Supabase session; keep it for a future "confirm phone on profile" if needed. Twilio (cost, DLT setup, not configured).
- **Consequences:** The hook needs a public HTTPS API URL (Render), so phone sign-in cannot be tried against a laptop-only API without a tunnel. Supabase dashboard: enable the Phone provider, add the Send SMS hook (URL + generated secret), set OTP length 6, expiry (e.g. 300 s) and SMS rate limits. India: the sending SIM's operator rules on bulk/promotional SMS apply; the gateway phone must stay online. In-memory per-phone limit assumes one API instance.

### ADR-032 — First bill made after the lease commits, by the nightly job's own per-lease code
- **Date:** 2026-12-07 · **Status:** Accepted
- **Context:** "Add occupant" now creates occupant + lease + deposit in one transaction, and the tenant should see the current month's bill at once, not after the nightly job. The billing module depends on the occupant module, so occupant code cannot call billing (module cycle), and billing's per-flat work runs in its own transaction (REQUIRES_NEW), which cannot see an uncommitted lease.
- **Decision:** `OccupantService.createLease` publishes `LeaseCreated`; `BillingService.onLeaseCreated` (`@TransactionalEventListener(AFTER_COMMIT)`) bills the months whose generation date has come (`InvoiceCalculator.firstBillPeriods`: this and next month, none if the lease starts after today) through `billLease`, the same method the nightly job and "Generate now" use. `existsMonthly` + `invoices_monthly_uq` keep it to one bill per month. A failure is logged and the nightly job retries.
- **Alternatives:** Bill inside the onboarding transaction (needs billing → occupant inversion or a third orchestrating module); wait for the nightly job (tenant sees nothing for up to a day, and orgs without the AUTO_INVOICE feature never).
- **Consequences:** The first bill is made for every new lease (dialog or "Add occupant"), even on plans without automatic invoices. If the API dies between commit and billing, the bill comes with the next nightly run.

### ADR-033 — Residents sign in with full name + mobile number + a 4-digit PIN from the owner
- **Date:** 2026-12-08 · **Status:** PIN part superseded by ADR-034 · replaces ADR-026 and the resident part of ADR-031 (owners keep Google / email / phone code)
- **Context:** The owner wants residents to sign in without Google, email or SMS codes: the owner types the tenant's flat, full name and mobile number, and the tenant signs in with those. Name and mobile alone are known to neighbours, so the owner chose a PIN on top. Sessions must still be Supabase sessions (RLS, Realtime).
- **Decision:** Invites store the name as typed (spaces collapsed, capitals kept) and the mobile; Spring makes a random 4-digit PIN (`SecureRandom`), shows it once and keeps only its BCrypt hash in `resident_invite_pins` (RLS on, no policies: no app user, not even the owner, can read it — a 4-digit PIN falls to its hash in seconds). `POST /api/v1/resident/login {name, phone, pin}` (public) matches open PIN invites of that mobile whose occupant is active, exact name, BCrypt PIN. Every wrong answer gets the same `WRONG_LOGIN` message; each 5th wrong try in a row locks the number 15 minutes, the 20th until **Reset PIN** (`locked_until = 'infinity'`), counted in the database. On success Spring finds the resident user by mobile (or creates a Supabase user through the Admin API with an internal email `r-<uuid>@residents.flatdesk.app`), links the flats (`user_flats`, occupant `user_id`), sets the password to HMAC-SHA256(`RESIDENT_LOGIN_SECRET`, user id) and signs in with the password grant; the app gets the refresh token and calls `auth.setSession`. The password is never stored nor sent to the app. Invites no longer expire. Family members are added by the main tenant with name + mobile and get their own PIN. Old resident logins were switched off once (`supabase/oneoff/20261209_resident_start_fresh.sql`).
- **Alternatives:** Name + mobile only (anyone who knows them gets the account, bills and ID documents); SMS code (owner asked to drop it); Supabase phone + password (the PIN would be the Supabase password: no exact-name check, and 4 digits is below Supabase's minimum).
- **Consequences:** A PIN is as safe as the channel the owner shares it on; Reset PIN is the recovery path (no self-service). Typing the name differently from the owner (capitals) fails, by design. Sign-in costs four Auth API calls (~1 s). A mobile number used by an owner/admin account cannot be a resident (`OTHER_ACCOUNT`). Render needs `RESIDENT_LOGIN_SECRET`.

### ADR-034 — Residents sign in with full name + mobile only (PIN removed)
- **Date:** 2026-12-08 · **Status:** Superseded by ADR-050 · superseded the PIN part of ADR-033 (the Supabase session flow stays)
- **Context:** The owner found the PIN step too much for tenants and asked for name + mobile only, accepting that anyone who knows both can open the account.
- **Decision:** `POST /api/v1/resident/login {name, phone}` matches open invites of that mobile (active occupant) with the exact name (capitals kept, spaces collapsed). Every 5th wrong try in a row locks the number 15 minutes; no permanent lock. The invite, Reset PIN and family dialogs show no PIN; `POST /invites/{id}/reset-pin` is removed. `resident_invite_pins` stays in the schema, unused (migrations are additive).
- **Alternatives:** Keep the PIN (ADR-033); SMS code (owner asked to drop it).
- **Consequences:** A neighbour who knows a tenant's exact name and mobile can see their bills and documents. The 15-minute lock only slows guessing. Adding a second factor later means a new ADR.

### ADR-035 — Speed on free plans: keep the API awake, cache pages, database stays in Sydney
- **Date:** 2026-12-08 · **Status:** Accepted
- **Context:** Both websites felt very slow. Measured: Render's free API sleeps after 15 idle minutes (next visit waits ~50 s); every Data API read to the Sydney database takes 0.8–1.2 s from India; a blank page while the Flutter app downloads; `main.dart.js` cached 1 hour so updates needed Ctrl+F5; most pages waited for the database on every visit; start-up waited for the Poppins font. The owner wants no paid plans and chose to keep Supabase in Sydney.
- **Decision:** Supabase Cron + pg_net pings `/actuator/health` every 10 minutes (one-off on production; 750 free Render hours cover one always-on service). Both `index.html` show an inline splash until `flutter-first-frame` and preconnect to Supabase, the API and gstatic. Vercel: everything `no-cache` (ETag revalidation) except `canvaskit/` (1 year, immutable) and `assets/`, `icons/` (1 day + stale-while-revalidate). Every page shows its last data at once and refreshes in the background (`Loaded.cacheKey`, `remember`/`recalled` for FutureBuilder pages). Poppins loads after the first frame.
- **Alternatives:** Render Starter ($7/month); moving Supabase to Mumbai (5–10x faster reads; owner said no for now); WASM renderer (needs cross-origin isolation, which breaks OAuth popups).
- **Consequences:** The first visit after a deploy still downloads ~1.2 MB of app code plus CanvasKit (from Google's CDN, usually cached). The first open of each page still waits for Sydney; moving the database to Mumbai stays the biggest remaining win.

### ADR-036 — One KYC decision per tenant, shown to the resident in 4 stages
- **Date:** 2026-12-08 · **Status:** Accepted
- **Context:** The owner approved or rejected each document on its own, and the resident never saw whether the owner had approved. The owner wants one decision for the whole KYC, a reason when rejecting, and the stage on the resident's dashboard.
- **Decision:** `occupants.kyc_status` NOT_SUBMITTED → SUBMITTED (profile saved + the 4 KYC documents AADHAAR, PAN, PHOTO, SIGNATURE live and not rejected) → APPROVED or REJECTED (reason 1–300 characters), plus `kyc_reviewed_at/by`, `kyc_reject_reason`. Spring recomputes it after saving the profile and after adding/removing a KYC document: complete → SUBMITTED (also from APPROVED or REJECTED, so a change after approval goes back to review), incomplete → NOT_SUBMITTED (a rejection stays until fixed). `POST /occupants/{id}/kyc/review {approve, reason}` (admin, only from SUBMITTED, else 409 `KYC_NOT_SUBMITTED`); approve also marks the 4 documents APPROVED; the resident gets an in-app notification (type DOCUMENT: `notifications.type` only allows BILL, PAYMENT, REMINDER, NOTICE, COMPLAINT, LEASE, DOCUMENT). `POST /documents/{id}/review` is removed. The resident app warns before editing details or replacing a document of an approved KYC.
- **Alternatives:** Per-document review (the old way; the resident gets no single answer); locking approved KYC completely (the tenant could not fix a changed address or phone).
- **Consequences:** Admin: banner + Approve/Reject on the tenant page, "KYC to review" chip on Occupants and the KYC tab on Residents. Resident: Complete your KYC (orange) / KYC under review (blue) / KYC rejected + reason + Fix now (red) / small green "KYC verified ✓".

### ADR-037 — Rent, charges and deposit paid by UPI + screenshot, approved by the owner (no gateway)
- **Date:** 2026-12-08 · **Status:** Accepted
- **Context:** The owner doesn't want a payment gateway. Without Razorpay the resident app had no working Pay now (a UPI link only, the deposit not payable) and the owner re-typed every payment by hand.
- **Decision:** Settings → Billing holds the UPI ID and an uploaded QR image (`org_settings.upi_qr_key`, Storage kind `qr`). Pay now (bills, one-time/monthly charges, the deposit) opens the UPI ID + QR + "Open UPI app"; the resident then uploads the screenshot (kind `proofs`) with the 12-digit UTR and the amount (≤ balance; the whole balance when partial payments are off) for **one** bill or the deposit: `POST /resident/payment-proofs` → `payment_proofs` PENDING (one waiting per bill, a UTR used once per org unless rejected). The owner sees them in Payments → "To approve (N)" and on the flat's Payments tab: **Approve** (`POST /payment-proofs/{id}/approve`) records a normal UPI payment through `PaymentService.recordInvoicePayment`/`recordDeposit` (reference = UTR, Idempotency-Key `proof:<id>`, receipt, bill/deposit updated, existing payment notification); **Reject** (`/reject {reason}`) stores the reason and notifies the resident (type PAYMENT), who can upload again. Until approved the bill shows "Paid ₹X · waiting for owner" and still counts as due. Razorpay, when configured, keeps working as before.
- **Alternatives:** Razorpay (owner said no); screenshot only (hard to verify); pay-all with one screenshot (owner chose one bill per proof).
- **Consequences:** The owner must check their bank app before approving; a fake screenshot is caught only by that check. The owner isn't notified of new screenshots (they see the count); add it if asked.

### ADR-038 — OpenAI reads UPI payment screenshots (server-side, advisory)
- **Date:** 2026-12-08 · **Status:** Accepted · extends ADR-037
- **Context:** Typing the 12-digit UTR is error-prone for residents and the owner has to compare every screenshot by eye.
- **Decision:** Spring sends the uploaded screenshot to the OpenAI Chat Completions API (`OPENAI_MODEL`, default `gpt-4o-mini`, strict JSON schema, temperature 0) from `payment/ScreenshotReader` with plain `java.net.http` (no SDK). `POST /resident/payment-proofs/read` fills the form (status, UTR, amount, date, payee); the values stay editable. On submit Spring reads the screenshot again (never trusting the app) and stores `payment_proofs.ai_read` + `ai_flags` (READ_FAILED, NOT_SUCCESS, UTR_CHANGED, AMOUNT_CHANGED, PAYEE_MISMATCH vs the owner's UPI ID, DATE_OLD > 7 days). The owner's card shows "Screenshot verified ✓" or a chip per warning; Approve/Reject are unchanged. The key lives only in Render's `OPENAI_API_KEY`; without it everything works with manual typing and every proof is flagged READ_FAILED. At most 10 reads per resident per hour (in memory).
- **Alternatives:** On-device OCR (no structure, poor on app screenshots); auto-approve on a clean read (a fake screenshot would pass — the owner must still check the bank).
- **Consequences:** Payment screenshots (names, UPI IDs, amounts) are sent to OpenAI — mention it in the privacy notice. About two API calls per payment (cents per month). A clean read is not proof of money received.

### ADR-039 — One mobile number = one person's account; conflicts refused at invite; move-out signs out
- **Date:** 2026-12-08 · **Status:** Accepted · extends ADR-034
- **Context:** `users.phone` is unique platform-wide. Inviting a number that already had an account (another owner's tenant, an owner, or a different person in the same org) only failed later, at the resident's login ("number already used"). Worse, `login` handed the existing account to *any* invite with that number: a second person invited with Ganesh's number signed in **as Ganesh** (his flat, bills, KYC). Moved-out residents stayed signed in on a "no invite" page.
- **Decision:** (1) `InviteService.phoneConflict` decides who may use a number: refused when it belongs to an owner/admin/guard (`OWNER_NUMBER`), a resident of another organization (`OTHER_OWNER`, org not named), or a different name in this org — account or open invite (`SAME_NUMBER_OTHER_PERSON`, names that person). Same name with other capitals = same person. Invite, family invite and the new `POST /invites/check` (called by the admin forms **before** saving the tenant) answer 409 `PHONE_IN_USE`. (2) At login, an existing account is used only when the typed name matches a name it already signed in with (`resident_invites.accepted_by`); otherwise the generic `WRONG_LOGIN` and a counted wrong try. (3) Move-out publishes `OccupantService.MovedOut`; the resident module revokes those invites in the same transaction. The resident app signs out a resident with no flats and the login page says "Your access to the flat has ended…".
- **Alternatives:** Per-org accounts for one number (bigger auth change; owner chose one account per number). SMS code at login (owner chose name + mobile only).
- **Consequences:** A tenant moving to another owner needs a new number or the old account removed. Supabase can't revoke a user's sessions by id from here: an ended resident's token still refreshes but RLS shows nothing and the app signs out on next load (ponytail: ban the auth user if instant sign-out is ever needed).

### ADR-040 — Full monthly rent on the payment day, no day maths; monthly charges billed at once
- **Date:** 2026-12-08 · **Status:** Accepted · supersedes the pro-rating in P1-BILL-04 / P1-OCC-06
- **Context:** The owner sets rent ₹3,000 with payment day 5; the resident was asked for ₹1,645.16 because the move-in month (and the move-out bill) were pro-rated by days. Owners expect the amount they typed. A monthly charge added mid-month only appeared on next month's bill unless the admin answered "Bill this month now?".
- **Decision:** `InvoiceCalculator` bills full amounts only. A lease's due date in a month is the payment day, or the move-in day when the tenant moves in after it (`dueFor`); a month is billed when the tenant lives there on that date; bills are made lead days before it. Move-out cancels unpaid monthly bills for months after the move-out month and makes no final bill; issued bills stay. `POST /charges` (new monthly charge) bills every month that already has its rent bill as a separate ADHOC bill at once (`billedNow`). A new lease saves its maintenance/water before the lease, so the first bill includes them.
- **Alternatives:** Keep pro-rating with an option (more settings, owner asked for none); edit the issued rent bill to add the charge (breaks "issued bills are never edited" and pending UPI proofs).
- **Consequences:** A tenant moving in on the 28th pays a full month then again on the 5th — the owner's choice. A cancelled monthly bill is still replaced by an ad hoc bill (unique index).

### ADR-041 — Super Admin on a separate operator website, counts only
- **Date:** 2026-12-09 · **Status:** Accepted
- **Context:** The platform owner needs to run the SaaS (organizations, plans, support, announcements). Operator pages inside the owners' admin site mixed two audiences, and an operator must not browse tenants' personal data.
- **Decision:** A third Flutter web app `apps/ops_web` (Vercel `flatapp-ops`, CLI-only) for SUPER_ADMIN, sign-in email + password + TOTP (`Tenant.superAdmin` needs `aal2`). Backend module `ops` reads aggregate SQL only: counts, totals, owner/staff contacts; audit entries as who · what · when (never before/after values). Support actions (suspend, disable/enable a login, remove a resident's account) need a reason and write `audit_logs` rows with `{op, reason}` only; disable sets `users.active = false` (the token hook already drops claims), the API refuses the user at once (`ACCOUNT_DISABLED`, 60 s cache) and Supabase bans the session. `announcements` is platform-wide (no `org_id`, like `plans`): an exception to rule 2, read-only for owners/staff, written by Spring.
- **Alternatives:** Keep `/ops` in the admin site (one deploy, but mixed audiences); read-only view of all tenant data or impersonation (more support power, much higher privacy risk).
- **Consequences:** One more Vercel project and CORS origin. Support that needs tenant data goes through the owner. First operator account is created once by a one-off script.

- **Amended 2026-12-09 (owner's decision):** the operator signs in with email + password only; no authenticator step, and `Tenant.superAdmin` checks the role only (no `aal2`). Risk: the operator account rests on one password, so it must be long and unique. Undo by restoring the `aal2` check and the setup page (git history, commit before this one).

- **Amended 2026-12-20 (owner's decision):** the operator page asks only for the password. The login behind it is fixed, `operator@flatapp-ops.vercel.app` (`config.operatorLogin`), created in Supabase Auth by the owner. Risk: the address is visible in the web code, so the password is the only protection and must be long and private.

### ADR-042 — Owners join by invitation only

> **Changed by ADR-047 (2026-12-18):** invitations are optional.

- **Date:** 2026-12-09 · **Status:** Accepted
- **Context:** Anyone could sign up on the owner website and create an organization. The platform owner wants to choose who becomes an owner.
- **Decision:** The operator invites an owner on the ops site (name, email and/or mobile, plan, valid till) into `owner_invites` (platform-wide, Spring-only: RLS on, no policies). `POST /onboarding` creates an organization only when an open invite matches the login's **own verified** email or phone (JWT claims, never typed values), applies the invited plan and marks the invite used, all in one transaction; otherwise 403 `INVITE_REQUIRED`, and `/me.invite = null` makes the set-up page show "by invitation only". Existing owners are unaffected. Email delivery uses Supabase Auth's invite (`/auth/v1/invite`, or `/otp` when the login already exists) through the owner's own Gmail SMTP configured in the Supabase dashboard (Supabase's built-in mailer reaches only team members, 2 an hour); an invite-email user chooses a password on the set-up page. A copyable message covers mobile-only invites and spam folders.
- **Consequences:** No new dependency. Sign-up stays open but leads nowhere without an invite. Email delivery depends on the SMTP settings in Supabase; a failed email still leaves the invite to share by hand.

### ADR-043 — Police verification decided by the operator

- **Date:** 2026-12-09 · **Status:** Accepted
- **Context:** Tenants must be police-verified. KYC only had a few police fields the owner filled by hand. The platform owner files applications on the state police portal for every organization and wants only the Super Admin to decide.
- **Decision:** New table `police_verifications` (one open application per tenant; SUBMITTED → APPROVED with a certificate, or REJECTED with a reason → resubmitted). The form is stored as `details jsonb`, validated by Spring records (`PoliceForm`), because it is wide and only read as a whole. Only the PRIMARY tenant applies; ID numbers are stored as their last 4 characters (the operator reads the full number from the scan). Files use the `police` kind under the organization's folder. Only `Tenant.superAdmin` approves (with the certificate upload) or rejects; each decision notifies the resident and is audited as `{op, reason}`. Owners read under RLS with no actions; `owner_seen_at` drives their badge. The old KYC police fields leave the apps (columns stay; migrations are additive).
- **Alternatives:** Owner approves (rejected: the operator files with the police); typed columns per field (rejected: ~60 columns never queried one by one).
- **Consequences:** No new dependency. Filing on the portal stays manual.

### ADR-044 — Rent agreement: owner starts, tenant completes, operator registers

- **Date:** 2026-12-12 · **Status:** Accepted
- **Context:** A Leave & License agreement needs both sides' details, two witnesses and documents, then registration on the state portal. The platform owner registers them for every organization, as with police verification (ADR-043).
- **Decision:** New table `rent_agreements` (one open request per lease): WAITING_TENANT → SUBMITTED → IN_PROCESS → REGISTERED (with the file), or REJECTED with a reason and `fix_by` OWNER / TENANT, so only that side can edit and resubmit; CANCELLED only while waiting for the tenant. `owner_part` and `tenant_part` are jsonb validated by Spring records (`AgreementForm`). The owner's details, witness 1 and per-property documents live in `agreement_profiles` and are **copied** into each request, so later changes never alter a sent one. Residents have no RLS read: Spring returns the agreement without the owner's document keys. Owners can open the tenant's documents. Registering also adds the file as the tenant's AGREEMENT document. The form and read-only cards are shared in `ui_kit` (`agreement.dart`).
- **Alternatives:** A column per field (rejected as in ADR-043); e-sign / portal API (rejected for now: new provider and cost); tenant starts the request (rejected: the owner sets the terms).
- **Consequences:** No new dependency. Registration on the portal stays manual. A change to the saved owner details reaches an open request only when the owner saves that request again.

### ADR-045 — roomsOne: one Android app for owners and tenants, built from the websites' code

- **Date:** 2026-12-15 · **Status:** Accepted (supersedes the "no Play Store release" and "Android-only plugins are not allowed" parts of ADR-019 for the resident and owner apps; the websites and the guard app stay as they are)
- **Context:** The owner wants a real Android app now and iOS later, with phone notifications, the camera and bottom tabs. Owners and tenants should install the same app.
- **Decision:** `frontend/apps/mobile_app` (name roomsOne, id `in.roomsone.app`, Android 8.0+, target API 36) has no screens of its own: it runs `AdminApp` or `ResidentApp` from the two website packages, chosen by the role after one shared login. What the browser did (pick, open and save files) goes through `DeviceIo` in `ui_kit/web_io.dart`, which only the app sets, so no phone plugin becomes part of a website build. Auth links come back with `in.roomsone.app://login-callback`. Poppins is bundled. Razorpay Checkout is a browser script, so the app uses UPI + screenshot (ADR-037). The operator stays on the operator website. First as an APK, then Google Play.
- **New packages (mobile_app only):** `file_selector`, `image_picker`, `path_provider`, `shared_preferences`, `url_launcher` (flutter.dev), `share_plus`, `open_filex`. All support iOS. `file_selector` instead of `file_picker`: maintained by the Flutter team and shares its file type with `image_picker`.
- **Alternatives:** Two apps (owner chose one); wrapping the websites in a WebView (no camera/UPI/notification quality, store rejection risk); native Kotlin (every screen written twice).
- **Consequences:** Screens must work without a browser: no `package:web`, `dart:js_interop` or `Uri.base.origin` outside `main.dart` and conditional imports. A screen change reaches websites on deploy but phones only with a new release. `in.roomsone.app` can never change after publishing. Google sign-in on the phone needs the link above in Supabase → Auth → Redirect URLs.

### ADR-046 — Owners sign in with Google or a mobile number only

- **Date:** 2026-12-15 · **Status:** Accepted (changes ADR-009 and the "chooses a password" part of ADR-042 for owners; the operator website keeps email + password)
- **Context:** The owner wants a shorter login page, in the app and on the owner website.
- **Decision:** The Owner / admin card has two buttons: Continue with Google, and Sign in with mobile number (SMS code, ADR-031). Email + password, sign-up, "Forgot password?" and the legal line are gone from the page; the sign-up and verify-email pages are deleted, and an invited owner no longer chooses a password. The Resident card is unchanged (ADR-034).
- **Alternatives:** One login for owners and tenants with SMS codes (the owner kept the two cards).
- **Consequences:** An owner needs a Google account with the invited email, or a mobile number linked to the login: a number typed only in the profile is not linked, and an SMS login with it opens a new, empty account. Rescue: `/forgot-password` on the website still works but is not linked. Email stays enabled in Supabase for the operator. SMS sign-in depends on the gateway phone being online. Google Play needs the privacy policy inside the app: it goes under More in Phase 5.

- **Amended 2026-12-20 (owner's decision):** the Owner / admin card also has email + password, because Google is not set up on the new project and SMS depends on one phone. Logins are made in Supabase (Authentication → Users); there is still no sign-up or "Forgot password?" on the page.

### ADR-047 — Owners can join without an invitation

- **Date:** 2026-12-18 · **Status:** Accepted (changes ADR-042)
- **Context:** The owner wants anyone to sign in with Google and start using the app, without an invite first.
- **Decision:** `POST /onboarding` creates an organization for any login that is not set up yet, on the FREE plan. An open invite matching the login's own verified email or phone still sets its plan and is marked used. The set-up page always shows the form; operator invites stay as a way to give a paid plan.
- **Consequences:** Anyone with a Google account or an Indian mobile number can create an organization; spam sign-ups are possible and are handled with the operator's disable / suspend tools (ADR-041). Undo: restore the `orElseThrow` in `AccountService.onboard` and the "by invitation only" card (git history).

### ADR-048 — React Native apps and Supabase Edge Functions, on a new project

- **Date:** 2026-12-19 · **Status:** Accepted, in progress (replaces ADR-006, ADR-008, ADR-019, ADR-020, ADR-028 and ADR-045 when the switch is done)
- **Context:** The owner wants React Native instead of Flutter and Supabase Edge Functions instead of Spring Boot on Render, on a new Supabase project in Mumbai (`zjycdbtlbmyapgwlhzul`). The old project in Sydney no longer answers; the owner chose to start fresh, without its data.
- **Decision:** One Expo app (Android for owner + tenant; three web builds) and Edge Functions in TypeScript (Hono, `postgres`) that keep the paths, JSON and error codes of the Spring API. Only Edge Functions write; apps read under RLS. Money is whole paise in code. Plan, checklists and gates: `plans/react-native-supabase.md`.
- **Alternatives:** Writing through supabase-js from the functions (no transactions, so unsafe for money); keeping Spring on Render (the owner wants one platform).
- **Consequences:** Functions have 2 s of CPU and 256 MB, so large files are made in small steps or in the app. Flutter and Spring stay in the repo until the switch is complete. New dependencies: Expo, React Native Web, supabase-js, Hono, postgres, pdf-lib, jose (tokens), fflate, jsQR. Excel files are written by our own small module (`_shared/xlsx.ts`) and pages by our own router (`app/src/core/nav.ts`), so no library is needed for either.
- **Amendment (2026-12-20):** web first. The owner skipped the Android app for now; the three websites replace the Flutter ones at the same addresses. The Android build still fails on Windows (native build paths longer than 260 characters); its code stays in `app/`.

### ADR-049 — Light bills from a photo of the meter

- **Date:** 2026-12-20 · **Status:** Accepted
- **Context:** Owners walk to every flat's electricity meter each month, write the number down, subtract and multiply by hand. They want to take a photo and get the bill.
- **Decision:** A printed sticker beside each meter has a QR code and a 6-digit number (5 random digits + a check digit, unique per organization, never changes). The app reads the QR code itself; OpenAI (`OPENAI_METER_MODEL`, default `gpt-4o`; same `OPENAI_API_KEY` as ADR-038) reads the number on the meter, and the sticker's digits when the QR code is not sharp. The owner sees the photo and confirms. The server works out units × price and makes a normal ad hoc ELECTRICITY invoice. `meter_readings` keeps every reading with its photo. The usual price per unit is in `org_settings.electricity_rate` and can be changed per reading. The first reading and a changed meter bill nothing; only the newest reading can be deleted, which cancels its unpaid bill. 300 photo readings per user per hour.
- **New dependency (server only):** `qrcode-generator` 1.4.4 (MIT, no dependencies of its own) draws the QR code in the PDF.
- **Alternatives:** Recognising the flat from the meter's serial number (hard to read, must be typed in once); adding units to the next monthly bill (later and harder to check); saving without the owner's check (a misread digit becomes a wrong bill).
- **Consequences:** Without the key, without credit or without internet for the photo, the owner types the number and everything else works. Meter photos go to OpenAI. One electricity meter per flat; water meters and shared meters wait.

### ADR-050 — Tenants sign in with a login ID and a password

- **Date:** 2026-12-20 · **Status:** Accepted (replaces ADR-034)
- **Context:** The owner wants each new tenant to get a login ID and password to share with the link. Name + mobile could be guessed by a neighbour.
- **Decision:** Login ID = the mobile number. The server makes the password at every invite (4 letters + 4 digits, no look-alikes, capitals do not matter) and returns it once; only a scrypt hash is kept in `resident_invite_pins`, which no app user can read. "New password" (`POST /invites/{id}/password`) replaces a lost one; account and flats stay. Family members get their own. The 15-minute lock after every 5th wrong try stays.
- **Alternatives:** The tenant chooses a password (one more step, and forgotten passwords need an SMS); sending it by SMS (the message log would hold it as plain text, so the SMS has only the link and login ID).
- **Consequences:** Invites from before this change have no password: the owner presses "New password" or "Share login" once. The password is as safe as the chat it is shared in.

### ADR-051 — Remove the Flutter and Spring Boot code

- **Date:** 2026-12-21 · **Status:** Accepted (completes ADR-048)
- **Context:** The live websites run from `app/` and `supabase/functions/`. The old folders took 3.3 GB, CI still tested only them, and their instructions misled readers.
- **Decision:** Delete `frontend/`, `backend/` and `render.yaml`. The Google Play privacy page moves to `app/assets/privacy.html`. CI now tests the live code.
- **Alternatives:** Keep them as a backup in the repo (git history already is one).
- **Consequences:** The old Android app can only be rebuilt from commit `c73f230`. The Render service keeps its last deploy until the owner suspends it.

---

### ADR-052 — Speed: open with the last visit's pages, small fonts, lighter server start

- **Date:** 2026-12-28 · **Status:** Accepted (replaces the parts of ADR-035 about the API and the database region)
- **Context:** Measured on the live site: every visit waited for `GET /me` (middle value 0.55 s, up to 2.8 s) before anything showed, then for the page's own data. Icons and three fonts were ~385 KB of ~815 KB. pdf-lib took most of the server's start-up time. The database and the Edge Functions are both in Mumbai (ap-south-1).
- **Decision:** `pageCache` is kept in this browser's storage for the signed-in person: the app opens with the last copy and refreshes it behind. At most 7 days and 1.5 MB; page data only for the same website version; removed at sign-out, for another person or a blocked login. Never kept: the settings forms, and anything the operator sees. Websites get Poppins as WOFF2 split into Latin and Hindi/Marathi, and an icon font with only the icons in use (`app/scripts/make-fonts.py`). The server loads pdf-lib only when it makes a PDF.
- **Consequences:** For a moment a page can show older amounts; when the refresh fails a message says so. Names and amounts stay on the device until sign-out, next to the login that could read them anyway. A new icon needs `make-fonts.py` (a test tells you).

### ADR-053 — Advance rent is a payment, and each bill it pays is another row

- **Date:** 2026-12-31 · **Status:** Accepted
- **Context:** Tenants give several months' rent together. A payment belonged to one bill and could not be more than its balance.
- **Decision:** `payments.type = 'ADVANCE'` is the money received (one receipt, no bill). Paying a bill from it is an `INVOICE` row with `mode = 'ADVANCE'` and `advance_id`, without a receipt; undoing that is a `REVERSAL` with the same `advance_id`; what is returned at move-out is a `REFUND` with `advance_id`. `v_advance` says what is left, `v_income` is the one rule for money received (dashboard, reports, operator): the advance counts on the day it is given, its uses never. `useAdvance` runs in the transaction that makes a bill; one advisory lock per tenant is taken before any bill row.
- **Alternatives:** A balance column on the tenant (can drift from the payments); making the future bills at once (light and other bills are not known yet).
- **Consequences:** Income of the month can be higher than its bills. Too much typed by mistake is still refused unless the app sends `advance: true`. Tenants cannot pay an advance online or by screenshot; the owner records it.

### ADR-054 — A caretaker is a role with its own few endpoints, not an owner with things hidden

- **Date:** 2026-12-31 · **Status:** Accepted
- **Context:** Owners let a caretaker collect cash and read meters, but must not show them profit or let them delete. The apps read most tables directly through RLS, so hiding buttons would protect nothing.
- **Decision:** `users.role = 'CARETAKER'`. No RLS policy names it, so a caretaker reads no table except their own user row. Everything they need comes from `/caretaker/*` (`withRole(["CARETAKER"])`), limited to `caretakers.property_ids` (null = all); owner and tenant endpoints refuse them. Login is mobile number + a password made by the server (hash only, 5 wrong tries lock it for 15 minutes), as for tenants. `payments.created_by` says who took the money. Removing a caretaker ends the login at once and keeps the user row for that name.
- **Alternatives:** The planned `SUB_ADMIN` with permission tables (P3): every policy and screen would need the checks. Hiding menus only: not safe.
- **Consequences:** A new caretaker ability needs an endpoint of its own. UPI, advance rent, reversals, changed meters and complaint status stay with the owner.

### ADR-055 — Pictures are our own small WebP files in the app

- **Date:** 2026-12-31 · **Status:** Accepted
- **Context:** Many users read little; the screens had only icons. The app must stay fast on slow phones.
- **Decision:** 16 pictures in one style, made with an image model, kept as transparent WebP in `app/assets/art` (under 65 KB each, checked by a test) and shown only through `Art` in `app/src/ui/art.tsx`. `EmptyState` picks one from its icon. They are decoration: hidden from screen readers, and an amount never gives up room for one.
- **Alternatives:** PNG (several times larger); a picture library or Lottie (a new dependency, not our style); stock photos (licences, mixed looks).
- **Consequences:** A new picture must match the style and the size limit. No new dependency, no server change.

### ADR-056 — Green with a little gold, main buttons at the bottom

- **Date:** 2027-01-01 · **Status:** Accepted (replaces the colours of ADR-017 and ADR-029)
- **Context:** The owner chose green reference designs and asked for buttons that are easier to reach. Many users hold the phone in one hand and read little.
- **Decision:** `C` in `app/src/ui/theme.ts` is deep green (`#12713F`), dark green instead of navy, and gold for one spot per screen. "On its way" states are blue (`info`), so they never look like "done". Charts pair green with amber, because green with red fails for colour-blind people. On phones a page's main buttons sit above the tabs, and the owner's tabs have a + for six daily jobs. A test checks the contrast (4.5) of the colour pairs.
- **Alternatives:** One + with a menu for tenants too (they have few jobs; round buttons on Home are enough); new pictures (the old ones were recoloured, no cost).
- **Consequences:** The owner's tabs are Home, Flats, +, Bills, More. PDFs made by the server use the same green and gold (`supabase/functions/_shared/pdf.ts`); an unpaid bill is amber there, so it never looks paid.

## Template

```markdown
### ADR-NNN — <short title>
- **Date:** YYYY-MM-DD · **Status:** Proposed | Accepted | Superseded by ADR-NNN
- **Context:** what problem or constraint forced a choice
- **Decision:** what we chose
- **Alternatives:** what else we considered and why not
- **Consequences:** what this makes easier/harder; follow-up work
```
