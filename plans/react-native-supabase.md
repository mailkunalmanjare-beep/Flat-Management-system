# Plan: React Native + Supabase Edge Functions

> Status: **Accepted** 2026-12-19 (ADR-048). The owner chose a **fresh start**: no data is moved from the old project. At the switch it replaces the "Stack" section and rules 1, 3, 5, 6 and 7 of `CLAUDE.md`.

## 1. Goal

Same product, same rules, same look. Replace Flutter with React Native, and Spring Boot on Render with Supabase Edge Functions, on the new Supabase project `zjycdbtlbmyapgwlhzul` (Mumbai).

**Done means:** every screen in section 5 and every endpoint in section 6 is ticked, all ported tests pass, and one full month (tenant → bill → payment → receipt → move-out) has run on a real phone and in the browser.

**Not in this work:** new features, redesign, iOS release, push notifications, open tasks in `plans/task.md`. Mixing these in is how a conversion loses things.

## 2. What exists today (measured 2026-12-19)

| Part | Size |
|---|---|
| Flutter | about 20,000 lines: owner 8,893, tenant 5,650, operator 1,922, shared 3,256, Android shell 251 |
| Server (Java) | about 11,700 lines, 19 modules, 143 endpoints |
| Database | 26 migrations, 39 tables, 58 access policies, 27 function and 33 trigger statements, 3 views, 7 scheduled jobs, 2 queues |
| Texts | owner 614, operator 198 (English); tenant 435 in English, Hindi, Marathi |
| Tests | 140 server, about 105 app, 15 database test files |

### Findings that affect the plan

1. **The live app is down.** The old project's address (`zeineqmyzvssfpqoeort.supabase.co`) no longer resolves, and the Render server times out. The old project is either paused or deleted; the saved token cannot see it, so we cannot tell which.
2. **The new project is empty**: no tables, logins, files or functions. Its sign-in settings are still defaults (Google off, phone off, no redirect addresses).
3. `.env` and `frontend/.env.web` still point to the old project.

## 3. Design

```
One Expo app (React Native, TypeScript)
 ├─ Android: roomsOne (in.roomsone.app) = owner + tenant
 └─ Web: 3 builds on the same 3 Vercel addresses = owner / tenant / operator
        │ reads: supabase-js, protected by row-level security
        │ writes: POST/PUT/DELETE to Edge Functions
Supabase (Mumbai)
 ├─ Edge Function `api`      all 141 app endpoints, same paths, same JSON
 ├─ Edge Function `hooks`    Razorpay webhook, Send-SMS hook (no login; signature checked)
 ├─ Edge Function `worker`   queue jobs; called by Cron with a private key
 └─ Postgres, Auth, Storage, Realtime, Cron, Queues, Vault: the same schema as now
```

| Choice | Decision | Why |
|---|---|---|
| App framework | Expo SDK 58, Expo Router, React Native Web, TypeScript strict | One code base for Android and all three websites, as today |
| Server code | Edge Functions (TypeScript, Hono) with a direct Postgres connection (`postgres`, built-in `SUPABASE_DB_URL`) | supabase-js cannot group several writes in one transaction. Money code needs transactions and row locks, so each Java `@Transactional` becomes one `sql.begin()` |
| API contract | Same paths, request and response JSON, and error codes as Spring | The old tests and screens tell us exactly what is right |
| Database | The existing 26 migrations, unchanged, then new ones | The rules that protect data are already there and tested |
| Who writes | Only Edge Functions. Apps keep read-only access | Same safety rule as today |
| Permissions | One `tenant()` helper (admin / owner / resident / superAdmin), org id required by every query helper | Same as `Tenant.java`; another organisation's id returns 404 |
| Money | Whole paise (integers) in code, `numeric(12,2)` in the database | JavaScript decimals make rounding errors |
| Dates | Business dates in `Asia/Kolkata`, as text `YYYY-MM-DD` | Servers run in UTC; avoids bills landing on the wrong day |
| Jobs | Cron → queue → `worker` through `pg_net`, plus a run every minute for messages | Replaces the Java poller |

### Platform limits (checked in the Supabase docs, 2026-12-19)

2 s of CPU and 256 MB per function worker, 150 s duration on the Free plan. So:

- **Invoice generation:** one queue message per organisation, small batches, safe to run twice (unique index stays).
- **Excel, PDF, receipts zip:** tested with the largest realistic data. If one exceeds the limit, the app builds that file itself from the same data.
- **Aadhaar QR:** the phone or browser shrinks the photo and reads the QR; the server only parses the result. The full number is still never stored.

## 4. Rules for the conversion

1. Port, do not reinvent: each TypeScript file names the Java or Dart file it came from.
2. Port a module's tests **before** its code. A module is done only when they pass.
3. Flutter and Spring stay in the repo, untouched, until section 9 is complete. Work happens on branch `rn-supabase`.
4. No secret goes into git, the app or a website. The app gets only the project address and the publishable key.
5. Nothing goes to Google Play or the live websites without the owner's explicit OK.

## 5. Screens (tick when it works on a phone and in the browser)

**Shared**
- [ ] Theme (Soft Blue v1, Poppins), cards, tables, forms, dialogs, chips, banners, phone and wide layouts
- [ ] Session, role routing, sign-out, disabled account, offline with Retry, Android back button
- [ ] Camera, gallery, files, PDF viewer, share, phone, WhatsApp and UPI links, downloads in the browser
- [ ] Languages: ARB texts converted by script, key counts compared

**Owner**
- [ ] Login (Google, mobile code), forgot / reset password, MFA, first set-up
- [ ] Home dashboard, announcements banner, More
- [ ] Properties, property page, building view, blocks, flats, bulk add, Excel import
- [ ] Flat page: occupants, lease, charges, invoices, payments, reminders
- [ ] Occupants: add, onboard, edit, documents, KYC review, Aadhaar QR, move-out and settlement
- [ ] Invoices, ad hoc bill, generate, cancel, payments, reverse, receipts, payment screenshots
- [ ] Expenses, complaints, notices, reports (PDF and Excel)
- [ ] Residents: invites, lease requests · police verification · rent agreements
- [ ] Settings: organisation, branding, billing rules, UPI QR, Razorpay, plan · security, audit log

**Tenant (English, Hindi, Marathi)**
- [ ] Login with name and mobile, no-access page
- [ ] Home, bills, bill detail, pay (UPI screenshot, Razorpay), payments, receipts
- [ ] Complaints: list, new, detail, live chat, rating · notices · notifications
- [ ] More: profile, documents, lease, family, police verification, rent agreement, delete account

**Operator (web only, not inside the Android app)**
- [ ] Login, dashboard, organisations, users, owner invites, announcements, plans, failed jobs
- [ ] Police verifications, rent agreements

**Also kept:** `/privacy.html` at the same address, because Google Play links to it.

## 6. Server modules (tick when the ported tests pass)

Order follows dependencies. The number is the endpoint count; they total 143.

- [ ] common: errors with trace id, permissions, money, dates, idempotency key, audit user, PDF
- [ ] auth 3 · platform 5 · file 2
- [ ] property 13 (with Excel import)
- [ ] occupant 10
- [ ] billing 7 · invoice job · overdue and late fee (already SQL)
- [ ] payment 15: cash, deposits, reversals, settlement, UPI screenshots, Razorpay
- [ ] resident 29: login, join, family, checkout, admin side
- [ ] expense 3 · complaint 4 · notice 2 · notification: SMS, WhatsApp, reminders, quotas
- [ ] report 1 (all reports, PDF and Excel)
- [ ] police 10 · agreement 18
- [ ] ops 18 · queue 2 (failed jobs and retry)
- [ ] hooks: Send SMS 1 (the Razorpay webhook is counted under payment)

## 7. Steps and gates

Each step ends with a check. The next one does not start until it passes.

| Step | Work | Gate |
|---|---|---|
| 0. Protect data | Find out whether the old project can be restored; if so, take a full backup first | Backup opened and row counts noted, or the owner confirms a fresh start |
| 1. Database | Apply the 26 migrations to the new project; fix the known out-of-date database tests (0003, 0011, 0015); token hook; storage bucket; cron | Object counts match; database tests pass, including "organisation A cannot read B" |
| 2. Server base | `common`, permissions, test runner, deploy of `api` | Wrong, expired and other-organisation logins are refused |
| 3. Server modules | Section 6, in order, tests first | All 140 server tests ported or listed with a reason; all 143 endpoints answered |
| 4. Money proof | Run the billing rules in Java and TypeScript on the same generated cases | Zero differences, to the paisa |
| 5. App base | Expo project, theme, session, languages, device features | Debug build on the emulator; three web builds open |
| 6. Screens | Tenant, then owner, then operator | Section 5 ticked; compared side by side with the Flutter screens at phone and desktop widths |
| 7. Full run | One complete month with made-up data; all roles; offline; large text | No open faults |
| 8. Switch | Section 8 | Owner's OK |

## 8. Switching over

1. Move data if the old project is recovered: logins first with the **same ids**, then tables, then files. Compare row counts and money totals per organisation. Razorpay secrets are encrypted per project, so they are re-saved, not copied.
2. Set up sign-in on the new project: Google, phone with the SMS hook, token hook, redirect addresses, email sender.
3. Store the server secrets (SMS gateway, OpenAI, tenant login) in Supabase.
4. Owners using Razorpay change the webhook address in their Razorpay dashboard.
5. Deploy the three websites to the same Vercel addresses.
6. Android: same package name and same upload key, version code 5 or higher, internal testing first. Everyone signs in again once.
7. Update the privacy policy where it names the hosting provider or location.
8. Keep Render and Flutter for 30 days, then remove them with the owner's OK.

**Going back:** possible only while the old database exists. If it is gone, the new project is the only copy from day one, so backups are set up before real data goes in.

## 9. Final checklist

- [ ] Sections 5 and 6 fully ticked
- [ ] Database, server and app tests pass
- [ ] Supabase security advisor shows no errors
- [ ] No secret found in the web files or the Android bundle
- [ ] Signed bundle installed and tried on a real phone
- [ ] `CLAUDE.md`, architecture, database, decisions and changelog updated

## 10. Needed from the owner

| What | When |
|---|---|
| Is the old Supabase project paused or deleted? Is its data needed? | Before step 1 |
| Google sign-in: add the new project's callback address in Google Cloud, and enter the client ID and secret in Supabase | Step 8; Google login cannot be tested before this |
| Replace the Supabase secret key that was pasted in chat | Before real data goes in |
| A phone for the final test | Step 7 |
| OK to publish the websites and the app | Step 8 |

## 11. Main risks

| Risk | Protection |
|---|---|
| Old data is gone | Step 0 comes first |
| A bill or payment is calculated differently | Step 4, whole paise, the same unique indexes and row locks |
| One owner sees another's data | Existing access rules, required org id, tests for each module |
| A heavy file exceeds the 2 s CPU limit | Largest-case tests in step 3; build the file in the app if needed |
| A feature is forgotten | The lists in sections 5 and 6 |

## Progress note (2026-12-19)

- Server (Edge Functions, migrations 0026–0028) is live on the new project. Nothing on branch `rn-supabase` is committed.
- App base written in `app/src/{core,device,ui}`; types are clean, but the UI has **not been run** on web or a phone yet.
- Router: own small one (`app/src/core/nav.ts`), not Expo Router. ADR-048 still has to say so.
- `app/index.ts` still imports the removed `./App`; it needs the entry file per build (`EXPO_PUBLIC_APP` = owner, tenant, ops, mobile).

Next, in this order:
1. `ui/routes.tsx`: draws `nav.stack` (a page under another stays mounted), loading gate without changing the address, Android back, close dialogs on browser back.
2. `useLoad`: reload quietly when a page comes back to the top and when a money notification arrives; clear its cache when the user changes.
3. Scroll to the first wrong field when a form is refused.
4. `ui/agreement.tsx` (shared person form, uploads, part card, `agreementMonths`).
5. Tenant screens and their tests, then owner, then operator (sources in `frontend/apps/*/lib`). Keep `/privacy.html` and the tenant site's `#rt=` sign-in.
6. `app.json`, web and Android builds, full month run, docs.

## Progress note (2026-12-20)

Web first, decided by the owner: the three websites and the functions are live on the new project at the old addresses. Checked: app tests and type check, a full live month (bill, payment, receipt, proof approval, complaint, police, agreement, move-out), Supabase security advisor (no errors), no secrets in the builds, every live file equal to the build. Test data removed, worker on.
Open: Google sign-in (client ID and secret), first operator login, new secret key, Android build (Windows path limit), real SMS and receipts ZIP with many receipts not tried.
