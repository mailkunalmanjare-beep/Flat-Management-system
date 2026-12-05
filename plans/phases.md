# Phase tracker

> **One page to see how far each phase is.** Tick a box when its part is built *and* checked (test or run).
> Detail per task stays in [task.md](task.md); requirement text in [PRD.md](../docs/PRD.md).
> Each line names DB (migration + RLS + pgTAP) · API (Spring) · UI (Flutter). A line is `[x]` only when all three parts it needs exist.
> Status: `[ ]` todo · `[~]` partly built · `[x]` built and checked in code (unit/slice tests, `flutter analyze`, web build) · `[!]` blocked (reason in task.md "Blocked").
> Live checks against the hosted Supabase project are tracked separately in §0 and in each phase's "done when" line.
>
> Last updated: 2026-12-05 (Phase 2 resident app built on the dev DB)

## Summary

| Phase | Theme | Progress |
|---|---|---|
| 0 Foundations | Supabase, auth, skeletons | see §0 |
| 1 Admin website | Owner runs everything | code complete · 3 small items open · live run pending |
| 2 Resident app | Residents self-serve | built · live sign-in check + Twilio/FCM/Razorpay keys pending |
| 3 Guard app | Gate + operations | not started (after Phase 2) |

---

## 0 · Foundations (M0)

- [~] Hosted Supabase dev project linked (URL, keys, JWKS in `.env`) — DB password still needed to apply migrations and run the API
- [ ] Migrations applied to the dev project; token hook registered in Auth → Hooks
- [x] Spring skeleton: security (Supabase JWT, `app_role`), `Tenant`, `ApiError`, `PageResponse`, modules, Modulith test
- [x] Flutter pub workspace: `core` (Supabase, session, API client), `ui_kit` (Soft Blue v1)
- [x] `file` module: Supabase Storage signed upload/download URLs (ADR-024; bucket from migration 0008)
- [x] `queue` module: pgmq consumer (jobs, notify + DLQs), Super Admin retry
- [x] Seed data for the demo org — `supabase/seed.sql` (local/CI only), 2026-12-05
- [~] CI: backend tests, Flutter analyze/test, pgTAP — `.github/workflows/ci.yml` written 2026-12-05; runs once the repo is on GitHub

## 1 · Admin website (M1 + M2)

### Auth & account
- [~] Sign up, verify email, login, reset password — P1-AUTH-01..03 (built; not yet tried against live Supabase)
- [~] Onboarding: org + invoice details — P1-AUTH-04 (first property step open)
- [~] Profile: name, phone — P1-AUTH-05 (photo + profile screen open)
- [x] TOTP for owners (optional) / Super Admin (mandatory) — P1-AUTH-06 (login code step + Security page, 2026-12-05)
- [~] Google sign-in — P1-AUTH-08

### Properties & flats
- [x] Properties + blocks — P1-PROP-01..03
- [x] Flats create/edit/archive, plan flat limit — P1-PROP-04..05
- [x] Flats grid coloured by dues — P1-PROP-06 (dues amount + colour on tiles, 2026-12-05)
- [x] Excel import — P1-PROP-07
- [x] Flat detail with all tabs — P1-PROP-08

### Occupants & leases
- [x] Occupants (add/edit, ID last 4, emergency contact) — P1-OCC-01
- [x] Leases, one active per flat, flat → OCCUPIED — P1-OCC-02, 03
- [x] Occupant documents (Supabase Storage) — P1-OCC-04
- [x] Deposits: due / received / refunded / deductions — P1-OCC-05
- [x] Move-out: final invoice → settlement → refund → PDF — P1-OCC-06
- [x] Occupant history per flat — P1-OCC-07
- [x] Lease end reminders (60/30/7) on dashboard — P1-OCC-08 (dashboard card, 2026-12-05)

### Billing
- [x] Flat charges (FIXED / PER_SQFT / PER_UNIT) — P1-BILL-01
- [x] Billing settings (due day, lead, grace, late fee, prefixes, UPI, bank) — P1-BILL-02
- [x] Monthly invoice generation (Cron → queue → Spring), pro-rating, numbering — P1-BILL-03, 04, 06
- [x] "Generate now" — P1-BILL-11
- [x] Ad hoc invoice — P1-BILL-05
- [x] Overdue + late fee (SQL + Cron) — P1-BILL-07, 08
- [x] Invoice PDF — P1-BILL-09
- [x] Cancel with reason — P1-BILL-10

### Payments
- [x] Offline payment, partial, receipt no. + PDF — P1-PAY-01..03
- [x] Payment history (flat, occupant, org) — P1-PAY-06
- [x] Deposit received / refund as payments — P1-PAY-07
- [x] Reverse a payment — P1-PAY-08
- [x] Razorpay payment link + webhook + nightly reconciliation — P1-PAY-04, 05

### Expenses, complaints, notices
- [x] Expenses + bill attachment + filters/totals — P1-EXP-01..03
- [x] Complaints: log, status flow, notes, list with age — P1-CMP-01..04
- [x] Notices to all / property / flats — P1-NOT-01
- [x] SMS / WhatsApp sending + message log + quotas — P1-NOT-02, 05, 06
- [x] Due reminders (−3, 0, +3, +7), on/off per org and flat — P1-NOT-03, 04

### Dashboard, reports, settings, operator
- [x] Dashboard KPIs + property/month filter — P1-RPT-01, 02
- [x] Reports + PDF/Excel export — P1-RPT-03, 04
- [x] Settings: organization, billing, reminders — P1-SET-01
- [~] Subscription: plan, usage, upgrade — P1-SET-02, 03 (plan + usage shown; upgrade goes through the operator for now)
- [x] Audit log viewer — P1-SET-04
- [x] Super Admin: orgs, suspend, plans, failed jobs — P1-OPS-01..04

**Phase 1 done when:** every box above is ticked, invoices generate automatically on the dev project, and the PRD §6 acceptance criteria pass.

## 2 · Resident app (M3)

### Onboarding
- [~] Admin invites occupant (email/phone, WhatsApp share); invite status; resend — P2-RES-01, 05, P2-ADM-01 (SMS goes out once Twilio keys are set)
- [~] Login → invite match → linked to flat — P2-RES-02 (Google + email code built, ADR-026; phone OTP when Twilio is enabled in Supabase)
- [x] Several flats + flat switcher — P2-RES-03
- [x] Family members — P2-RES-04
- [x] Move-out removes access — P2-RES-06 (trigger, pgTAP 0011)

### Bills & payments
- [x] Home: total due, next due date, Pay, notices, complaints — P2-RBL-01
- [x] Bills tabs + detail + PDF — P2-RBL-02
- [~] Pay with Razorpay Checkout (web) + partial — P2-RBL-03, 04 (built; needs Razorpay keys; shows UPI details until then)
- [x] Receipt right after payment; history; deposit status — P2-RBL-05, 06

### Complaints
- [x] Raise with photos + preferred time — P2-RCM-01
- [x] Status + live chat (both sides) — P2-RCM-02, P2-ADM-04
- [x] Rate / reopen — P2-RCM-03

### Notices, notifications, lease
- [x] Notices feed with read status — P2-RNT-01
- [~] Web push (FCM) + notification centre — P2-RNT-02, 03, P2-ADM-05 (live in-app centre built; FCM push needs Firebase keys)
- [x] Documents: view + upload for review — P2-RNT-04, P2-ADM-03
- [x] Lease info + renew / vacate requests — P2-RNT-05, P2-ADM-02
- [x] Hindi + Marathi — P2-RNT-06 (resident app)
- [x] Delete account — P2-RNT-07 (anonymised after 30 days, migration 0012)

**Phase 2 done when:** a resident invited from the admin website logs in, sees only their flats' bills, pays, and the admin sees it — in both apps.

---

## Phase reports

> After each phase: what was built, how it was checked, what is open, what the owner must do.

### Phase 1 — Admin website · 2026-12-04 · code complete

**What was built**
- **Database (5 migrations, 0003–0007):** occupants, leases, deposits, documents · charges, invoices, items, payments, payment links · expenses, complaints + one shared comment thread, notices, message log, audit log · balance/defaulter views, `dashboard_summary`, late-fee function, audit triggers · pg_cron schedules + pgmq queues. RLS on every table; apps can read but never write.
- **Backend (Spring, 13 modules):** every Phase 1 write endpoint, nightly invoice generation (idempotent, pro-rated, gap-safe numbers), offline + online payments (idempotent), receipts / invoices / settlements / reports as PDF, Excel exports, SMS + WhatsApp with quota and retries, Razorpay links + signed webhook + nightly reconciliation, queue worker with dead-letter retry, Super Admin.
- **Admin website (Flutter):** 14 screens: dashboard, properties, flat detail (6 tabs), occupants, invoices + detail, payments, expenses, complaints + thread, notices + message log, reports, settings (5 tabs), operator console. All text in ARB (ready for Hindi/Marathi).
- **Phase 2 ready parts (built now so the two apps fit):** `complaint_comments.internal` (admin notes vs resident chat in one thread), Razorpay Checkout order + verify, `occupants.user_id` link, resident close/rate on complaints.

**How it was checked**
- Backend: 49 tests green (invoice maths incl. the PRD pro-rating example, money rounding/format, signatures, complaint flow, security, module boundaries).
- Database: pgTAP file with 20 checks (late fee once, balances, org isolation, no app writes) — written, runs when the DB is linked.
- Frontend: `flutter analyze` clean, 13 tests green, `flutter build web` OK.

**Still open in Phase 1** — self-serve plan upgrade (P1-SET-03); CI runs once the repo is pushed to GitHub.

**What you (the owner) need to do next**
1. Put the database password in `.env` (`DB_PASSWORD`, Supabase → Project Settings → Database) — then I apply migrations 0001–0007, run the pgTAP tests and start the API.
2. Supabase → Authentication → Hooks: enable **Custom Access Token** → `public.custom_access_token_hook`.
3. When ready (each feature works without the others): Twilio + WhatsApp keys (messages), Razorpay test keys + webhook secret (online payments; webhook URL `/api/v1/webhooks/razorpay`).
4. Then try one full cycle on the dev site: property → flat → occupant → lease → charges → Generate now → record payment → receipt PDF → dashboard.
