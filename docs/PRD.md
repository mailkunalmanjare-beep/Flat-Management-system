# PRD — Flat Management SaaS

| | |
|---|---|
| **Version** | 1.0 (draft for development) |
| **Date** | 2026-12-02 |
| **Status** | Ready for Phase 1 development |
| **Companion docs** | [architecture.md](architecture.md) · [database.md](database.md) · [uiux.md](uiux.md) · [decisions.md](decisions.md) · original System Design: [source/system-design.md](source/system-design.md) |
| **Stack** | Flutter: web for all apps (ADR-019) + one Android app for owners and tenants (ADR-045) · Spring Boot · Supabase (Postgres, Auth, RLS, Data API, Realtime, Cron, Queues, Vault, Storage) · SMS Gateway for Android (ADR-031) · Razorpay · WhatsApp Cloud API · FCM |

---

## 1. Product summary

A multi-tenant SaaS for flat owners in India to manage their properties, tenants, rent, maintenance, expenses and complaints from one admin website, then give residents a web app they can install on their phone (Phase 2) and add gate security with a guard app (Phase 3).

**Problem.** Owners track rent, deposits, dues and repairs in notebooks, Excel and WhatsApp. They miss payments, forget lease end dates, cannot show residents a clear ledger, and have no record of who entered the building.

**Solution.** Automatic monthly invoices, online and offline payment tracking, reminders by SMS/WhatsApp, a complaint desk, notices, a live dashboard, and later a resident app and a guard app — all sold as a subscription per flat.

---

## 2. Goals and success metrics

| Goal | Metric | Target (6 months after Phase 1 launch) |
|---|---|---|
| Owners adopt the product | Paying organizations | 100 |
| Billing runs itself | Invoices generated automatically vs manually | ≥ 95% automatic |
| Owners get paid on time | Invoices paid by due date + grace | ≥ 70% |
| Online collection | Share of payments made online (Razorpay) | ≥ 40% (after Phase 2) |
| Complaints get closed | Median time from OPEN to RESOLVED | < 72 hours |
| Retention | Monthly logo churn | < 3% |
| Reliability | API availability | ≥ 99.5% |

---

## 3. Users and roles

| Role | Phase | App | Sign-in | What they do |
|---|---|---|---|---|
| Super Admin | 1 | Admin website (operator pages) | Email + password + TOTP | Manages organizations, plans, failed jobs, support |
| Owner Admin | 1 | Admin website | Email + password | Owns the organization; full access |
| Resident (tenant / family) | 2 | Resident web app (installable) | Phone OTP | Pays bills, raises complaints, reads notices, approves visitors (P3) |
| Sub-admin / Manager | 3 | Admin website | Email invite + password | Works on assigned properties with granted permissions |
| Guard | 3 | Guard web app (installable) | Phone OTP | Logs visitors, parcels, vehicles, patrols; responds to SOS |

### Personas
- **Ramesh, 52, owns 18 flats in two buildings.** Collects rent by UPI and cash, chases late payers on WhatsApp, keeps a register. Wants: "Who hasn't paid this month, and remind them for me."
- **Priya, 29, tenant.** Wants to pay rent from her phone, get a receipt, and report a leaking tap without calling the owner.
- **Suresh, guard.** Basic Android phone (uses the app in Chrome), patchy internet at the gate. Wants big buttons and something that works offline.

---

## 4. Scope by phase

| Phase | Theme | Apps | Pricing plans unlocked |
|---|---|---|---|
| **1** | Owner runs everything from the admin website | Admin website | Free, Basic |
| **2** | Residents self-serve | + Resident web app | Basic, Pro |
| **3** | Gate security and operations | + Guard web app | Pro, Premium |
| 4 (later, not in this PRD) | Scale, AI, marketplace, white-label | — | Enterprise |

### Out of scope for Phases 1–3
- iOS app (after the Android app, same code; needs its own plan)
- Full double-entry accounting, balance sheet, GST filing
- Marketplace, ads, AI features
- Multiple currencies or countries (India only, INR only)
- White-label apps, public API

### Android app roomsOne (ADR-045)

| ID | Requirement | Priority |
|---|---|---|
| MOB-01 | One app: one login (Owner / Resident); the role decides which side opens, also after a restart. Sign-out returns to the login; a tenant who moved out reads why. Operator accounts are sent to the operator website | Must |
| MOB-02 | Photos from camera or gallery, files, PDFs in the phone's viewer, other downloads through the share sheet; phone, WhatsApp and UPI links open their apps | Must |
| MOB-03 | Phone design: bottom tabs, cards instead of wide tables, full-screen forms; no overflow at 320–600 px wide and 130% text size; tablets keep the website layout | Must |
| MOB-04 | Push notifications when the app is closed; a tap opens the right page; none after sign-out | Must |
| MOB-05 | Signed release: APK, then Google Play | Must |

---

## 5. Requirement conventions

- IDs: `P1-AUTH-01` = Phase 1, module AUTH, requirement 01. Use these IDs in tickets, branches and tests.
- **Priority:** `Must` = release blocker · `Should` = in the phase unless it slips · `Could` = if time allows.
- **AC** = acceptance criteria, written to be tested directly.
- All money in INR, two decimals, stored as `numeric(12,2)`; all dates shown in IST (Asia/Kolkata).
- Every list screen has search, filters, pagination (default 20) and Excel export unless stated.

---

## 6. Phase 1 — Admin website

### 6.1 Authentication and account (AUTH)

| ID | Requirement | Priority |
|---|---|---|
| P1-AUTH-01 | Owner joins with Google or a mobile number; no sign-up form (ADR-046, 2026-12-15); no invitation needed (ADR-047, 2026-12-18) | Must |
| P1-AUTH-02 | Google or the SMS code proves the email or mobile number before the first login (ADR-046) | Must |
| P1-AUTH-03 | Owner login: Continue with Google, or mobile number + SMS code; no email + password (ADR-046, 2026-12-15) | Must |
| P1-AUTH-04 | First login runs onboarding: organization name, owner name and mobile, first property. Invoice details (due day, invoice/receipt prefixes, UPI ID) are not asked: they start at defaults (5th, `INV`, `RCP`, no UPI) and are edited in Settings → Billing rules (changed 2026-12-06). Open to any login on the FREE plan; an operator invite (P1-OPS-09) sets its plan (ADR-047, 2026-12-18) | Must |
| P1-AUTH-05 | Profile edit: name, phone, photo; change password | Must |
| P1-AUTH-06 | Optional two-factor (TOTP) for Owner Admin; Super Admin uses email + password only (ADR-041 amendment, 2026-12-09) | Should |
| P1-AUTH-08 | "Continue with Google" on login (Supabase Google provider); new Google users go through the same onboarding, where the phone number is asked | Should |
| P1-AUTH-07 | Session stays signed in until logout or 30 days of inactivity (Supabase session inactivity timeout); logout clears it | Must |

**AC**
- Password ≥ 8 characters with a letter and a number (Supabase Auth password policy). Repeated failed sign-ins are throttled by Supabase Auth rate limits (configured in the dashboard).
- An unverified email cannot reach any screen except "Check your email".
- After onboarding the JWT carries `org_id` and `app_role = OWNER_ADMIN` (custom claims; the standard `role` claim stays `authenticated`); the session refreshes without logging out.
- Reset link expires in 1 hour and works once.

### 6.2 Properties, blocks and flats (PROP)

| ID | Requirement | Priority |
|---|---|---|
| P1-PROP-01 | Create, edit, archive a property: name, address, city, state, pincode, photo | Must |
| P1-PROP-02 | One organization can hold many properties (limit by plan) | Must |
| P1-PROP-03 | Optional blocks/wings per property; rename a block; delete a block together with its flats unless one has a tenant | Must |
| P1-PROP-04 | Create, edit, archive a flat: number, floor, block, type (Single room/1RK/1BHK/2BHK/3BHK/4BHK/Shop/Office), area in sq ft, status | Must |
| P1-PROP-05 | Flat status: VACANT, OCCUPIED, MAINTENANCE — OCCUPIED set automatically by an active lease; a tenant without a lease shows "Lease missing" + Add lease (the stored status stays VACANT) | Must |
| P1-PROP-06 | Flats grid view coloured by status and by dues (paid / due / overdue) | Must |
| P1-PROP-07 | Bulk import flats from an Excel template, with a row-by-row error report | Should |
| P1-PROP-08 | Flat detail page: occupant, lease, charges, invoices, payments, complaints, documents, history | Must |
| P1-PROP-09 | Add a whole building's flats at once (floors × flat types per floor, block chosen or new), all or nothing; building view of flats floor by floor; numbers with no letter, one letter (S101 or S1) or a letter for each type (S for single rooms, D for 1RK) | Should |

**AC**
- Flat number is unique within a property + block; a duplicate shows an inline error.
- Creating a flat beyond the plan's flat limit is blocked with an "Upgrade plan" message.
- A flat with an active lease cannot be archived.
- Import of 500 rows finishes in under 30 seconds; bad rows are skipped and listed with the reason.

### 6.3 Occupants and leases (OCC)

| ID | Requirement | Priority |
|---|---|---|
| P1-OCC-01 | Add an occupant to a flat: name, phone, email, kind (TENANT / FAMILY / SELF), members count, ID proof type + last 4 digits, emergency contact | Must |
| P1-OCC-02 | Create a lease: start date, end date, monthly rent (> 0), deposit amount, yearly increase %, payment day of month (1–28) and grace days (0–15) — both default from Settings → Billing rules; optional fixed monthly maintenance / water (flat charges, P1-BILL-01). Changing rent, day or grace applies from the next bill and is in the audit log. Flat detail and Occupants show "Rent ₹X due on the Nth" | Must |
| P1-OCC-03 | Only one ACTIVE lease per flat | Must |
| P1-OCC-04 | Upload documents per occupant: rent agreement, ID proof, police verification, photo (PDF/JPG/PNG). The admin approves or rejects the whole KYC once (reason required to reject); Occupants filter "KYC to review" (ADR-036) | Must |
| P1-OCC-05 | Deposit tracking: amount due, received, refunded, deductions | Must |
| P1-OCC-06 | Move-out: end date → unpaid bills for months after the move-out month cancelled, issued bills unchanged, no pro-rated bill (ADR-040) → deposit settlement (deposit − dues − deductions) → refund entry → settlement PDF | Must |
| P1-OCC-07 | Occupant history per flat (past occupants and leases, read-only) | Must |
| P1-OCC-08 | Lease end reminders on the dashboard (60/30/7 days) | Should |
| P1-OCC-09 | Bring in an old register: photo of a page or Excel file → AI proposes rows (flat, tenant, mobile, family, rent, deposit, start) → owner corrects every row → Add all (each row saved on its own; rent makes a lease, only this month is billed) | Should |
| P1-OCC-10 | Add tenant for a family (with a family photo) or for bachelors: any number of people with their details and Aadhaar, PAN and photo, one of them chosen as the payer of the rent | Must |
| P1-OCC-11 | Family members of a tenant: name, relation to the main person, optional mobile number, Aadhaar, PAN, photo and another document; when adding the tenant or later on the flat's page (add, correct, remove) | Must |
| P1-OCC-12 | Room photos by place (walls, floor, door, window, fan, lights, kitchen, taps, bathroom, other) when the tenant comes and when they leave, side by side; the tenant sees them too | Must |
| P1-UX-01 | Pictures in one style on the login, home cards, choices, empty pages and good moments; small files, hidden from screen readers | Should |
| P1-UX-02 | One form style in all apps: label above a large box, icon, clear mistakes, lists from the bottom on phones, one tap for few answers | Must |
| P1-UX-03 | Green design in all apps; daily jobs one tap from Home and from the + on phones; main buttons at the bottom | Must |
| P1-UX-04 | Expenses: a form of taps (amount, kind, day, property, bill photo); phones show the month, the kinds and the days | Must |
| P1-UX-05 | The app's own logo (red account book with ₹) on the login pages, menu, loading page, browser tab and phone icon | Must |
| P1-UX-06 | Light bills: meters first, one tap to a new reading with the last number above it, take the money for a light bill in the list | Must |
| P1-UX-07 | Bills: plain words, counts for not paid / late / paid, unpaid first, take the money and remind in the list | Must |
| P1-VOICE-01 | Voice for people who type slowly or cannot read: 🎤 Speak turns speech (Hindi, Marathi, English, mixed) into text in the complaint description, the notice message and the expense note; a tenant can add a voice note (≤ 2 min) to a complaint and an owner can send a notice as a voice message; the other side plays it. Recordings are private files; only the tenants of the notice's flats can play a voice notice. | Phase 1 |
| P1-I18N-01 | The owner app in English, Hindi and Marathi, chosen on the login page, in More or in Settings, and remembered on the device | Must |

**AC**
- Phone is a valid Indian mobile (+91, 10 digits); stored in E.164.
- Only the last 4 digits of any ID number are saved.
- Documents: max 10 MB PDF, 5 MB image; stored in a private Supabase Storage bucket; viewable only by the organization.
- Settlement PDF shows deposit, each deduction, pending dues and the refund amount; the sum must balance to ₹0.00.

### 6.4 Charges and billing (BILL)

| ID | Requirement | Priority |
|---|---|---|
| P1-BILL-01 | Per-flat charges besides rent: maintenance, water, electricity, parking, other — FIXED, PER_SQFT or PER_UNIT, with active-from / active-to dates | Must |
| P1-BILL-02 | Organization billing settings: due day (1–28), generation lead days, grace days, late fee (fixed ₹ or % of unpaid), invoice/receipt prefixes, UPI ID, bank details, logo | Must |
| P1-BILL-03 | Automatic monthly invoice for every flat with an active lease (rent + active charges), generated lead days before the lease’s payment day, due on that day; one per flat + month (re-runs create nothing) | Must |
| P1-BILL-04 | No day maths (ADR-040): the move-in month is the full rent, due on the move-in day when that is after the payment day; every later month the full rent on the payment day. A month is billed when the tenant lives there on its due date | Must |
| P1-BILL-05 | Ad hoc invoice for one-off charges (repairs, penalties) | Must |
| P1-BILL-06 | Invoice numbering per organization per financial year, no gaps from failures (e.g. `INV/2026-27/0001`) | Must |
| P1-BILL-07 | Invoice statuses, computed never typed: PAID (balance 0), OVERDUE (from the day after due date + the bill’s grace days, balance left), PARTIAL (some paid), UNPAID; CANCELLED by the admin | Must |
| P1-BILL-08 | Late fee added once when due date + grace days passes | Must |
| P1-BILL-09 | Invoice PDF (logo, flat, occupant, line items, total, paid, balance, UPI/bank details, payment link if any) | Must |
| P1-BILL-10 | Cancel an invoice with a mandatory reason (kept in audit log) | Must |
| P1-BILL-11 | "Generate now" for a property and month, for the admin | Should |

**Business rules**
- A new monthly charge whose month already has its rent bill gets its own bill for that month at once (full amount, Pay now); later months carry it on the rent bill (ADR-040).
- Generation date = the lease's due date minus lead days (default lead = 5); it can fall in the previous month (due 5 Jan, lead 5 → generated 31 Dec). Job runs daily at 00:30 IST.
- A cancelled monthly invoice is not regenerated; the replacement is an ad hoc invoice for the same period.
- PER_SQFT amount = rate × flat area; PER_UNIT = rate × units (units entered on the invoice or, in P3, from meter readings).
- Rounding: each line rounded half-up to 2 decimals; total = sum of lines.
- Late fee: fixed amount, or % of unpaid balance at the moment it is applied; one late-fee line per invoice, ever.
- Monthly invoice is unique per flat per month; a re-run never creates a duplicate.

**AC**
- Running generation twice for the same month creates zero extra invoices.
- Rent ₹3,000, payment day 5, lease starting 8 Dec → December bill ₹3,000.00 due 8 Dec; January ₹3,000.00 due 5 Jan (ADR-040).
- Overdue status and late fee appear by 01:00 IST the day after grace ends.
- Cancelled invoices are excluded from dues and reports but remain visible with a "Cancelled" badge.

### 6.5 Payments (PAY)

| ID | Requirement | Priority |
|---|---|---|
| P1-PAY-01 | Record offline payment: amount, mode (CASH/UPI/CHEQUE/BANK), reference, date, note. Residents' UPI screenshots wait in Payments → "To approve" and on the flat page; Approve records a UPI payment (reference = UTR), Reject needs a reason (ADR-037). Settings → Billing holds the UPI ID and QR image | Must |
| P1-PAY-02 | Partial payments allowed; balance carried on the same invoice | Must |
| P1-PAY-03 | Receipt with its own number and PDF, created on every payment | Must |
| P1-PAY-04 | Razorpay payment link for an invoice, sent by SMS/WhatsApp | Must |
| P1-PAY-05 | Online payment auto-marks the invoice via Razorpay webhook | Must |
| P1-PAY-06 | Payment history per flat, per occupant and for the organization | Must |
| P1-PAY-07 | Deposit received and deposit refund recorded as payments of type DEPOSIT / REFUND | Must |
| P1-PAY-08 | Reverse a wrongly recorded offline payment (with reason; creates a reversal entry, never deletes) | Should |
| P1-PAY-10 | After a recorded payment, a deposit or an approved UPI screenshot, the owner can send the receipt text to the tenant on WhatsApp with one tap, in the tenant's language | Must |
| P1-PAY-11 | Advance rent: a tenant can pay more than what is due; one receipt; it pays the open bills, then each new bill by itself; what is left is shown to owner and tenant and returned at move-out | Must |

**AC**
- A payment larger than the invoice balance is rejected.
- The same Razorpay payment delivered twice (webhook retry) creates exactly one payment.
- If the webhook is late, the nightly reconciliation marks the invoice paid by next morning.
- Receipt PDF is available within 10 seconds of the payment.

### 6.6 Expenses (EXP)

| ID | Requirement | Priority |
|---|---|---|
| P1-EXP-01 | Add expense: property, category (Repair, Electricity, Water, Salary, Tax, Cleaning, Security, Other), amount, date, vendor, note | Must |
| P1-EXP-02 | Attach bill photo/PDF | Must |
| P1-EXP-03 | Filter by property, category, date range; totals shown | Must |
| P1-EXP-04 | Custom categories per organization | Could |

### 6.7 Complaints (CMP)

| ID | Requirement | Priority |
|---|---|---|
| P1-CMP-01 | Admin logs a complaint for a flat or common area: category, priority (LOW/MEDIUM/HIGH/URGENT), title, description, photos | Must |
| P1-CMP-02 | Status flow: OPEN → IN_PROGRESS → RESOLVED → CLOSED; RESOLVED can be REOPENED | Must |
| P1-CMP-03 | Notes per complaint; resolution date recorded | Must |
| P1-CMP-04 | Complaint list with filters and age (days open) | Must |

### 6.8 Notices and reminders (NOT)

| ID | Requirement | Priority |
|---|---|---|
| P1-NOT-01 | Create a notice for all flats, one property, or selected flats | Must |
| P1-NOT-02 | Send notice by SMS and/or WhatsApp | Must |
| P1-NOT-03 | Automatic due reminders at configurable offsets (default −3, 0, +3, +7 days) | Must |
| P1-NOT-04 | Reminder on/off per organization and per flat; each flat can have its own reminder days (else the organization's) | Should |
| P1-NOT-05 | Message log: channel, recipient, status (QUEUED/SENT/DELIVERED/FAILED), time | Must |
| P1-NOT-06 | Message quota per plan; sends blocked with a clear message when the quota is used up | Must |
| P1-NOT-07 | Language of messages to tenants (English, Hindi, Marathi): one for the organization, optionally another per tenant; SMS and the owner's WhatsApp messages use it. A notice can be translated and checked before it is sent | Must |

**AC**
- No reminder is sent for a PAID or CANCELLED invoice.
- A failed send is retried up to 5 times, then shown as FAILED in the log.
- SMS templates are DLT-registered before go-live (operational prerequisite).

### 6.9 Dashboard and reports (RPT)

| ID | Requirement | Priority |
|---|---|---|
| P1-RPT-01 | Dashboard: properties, flats, occupied vs vacant, this month billed / collected / pending, overdue amount, expenses, net income, open complaints, leases ending in 30 days | Must |
| P1-RPT-02 | Property filter and month picker on the dashboard | Must |
| P1-RPT-03 | Reports: monthly collection, dues & defaulters, expenses by category, income vs expense (monthly/yearly), flat ledger | Must |
| P1-RPT-04 | Export every report to PDF and Excel | Must |
| P1-RPT-05 | Reports as charts: an overview of the last 1, 3, 6 or 12 months for all or one property, and a chart above the entries of every report | Must |
| P1-RPT-06 | "To do today" on Home: people to remind, payments to check, complaints, meters to read, leases ending; each line opens its page | Must |
| P1-CTK-01 | Caretaker login: takes cash with a receipt, reads meters, sees open complaints, for all or chosen properties; never sees income, expenses or reports and deletes nothing; the owner sees who took each payment | Must |

**AC**
- Dashboard loads in under 2 seconds for an organization with 500 flats.
- Dashboard numbers equal the sum of the underlying invoices and payments (verified by test).

### 6.10 Settings and subscription (SET)

| ID | Requirement | Priority |
|---|---|---|
| P1-SET-01 | Organization profile, logo, invoice details, billing rules, reminder rules | Must |
| P1-SET-02 | Current plan, flat count vs limit, message quota used, renewal date | Must |
| P1-SET-03 | Upgrade/downgrade plan; subscription paid by Razorpay | Should |
| P1-SET-04 | Audit log viewer (who changed what money/lease data, when) | Should |
| P1-SET-05 | White-label branding: the owner sets a brand name and logo (PNG/JPG ≤ 2 MB) in Settings → Organization; it replaces "FlatDesk" in the admin sidebar and tab, the resident app header and tab, invoice/receipt/settlement/report PDFs and the Razorpay checkout. Owner only; empty name = business name; no logo = FlatDesk mark; sign-in pages stay FlatDesk; no "Powered by" | Should |

### 6.11 Super Admin (OPS)

| ID | Requirement | Priority |
|---|---|---|
| P1-OPS-01 | List organizations with plan, flats, status, last activity | Must |
| P1-OPS-02 | Suspend / reactivate an organization | Must |
| P1-OPS-03 | Edit plans, prices, limits, feature flags | Must |
| P1-OPS-04 | View failed background jobs (dead-letter queue) and retry them | Must |
| P1-OPS-05 | Operator dashboard: organizations (active / suspended / per plan), flats, active tenants, resident logins, new organizations per month (12), plans expiring in 7 days, money recorded this month, failed jobs (ADR-041) | Must |
| P1-OPS-06 | Organization detail: owner/staff contacts, plan + valid till, usage vs limits (flats, messages), tenants and resident counts, last activity, latest 50 audit entries as who · what · when only; suspend / reactivate with a reason | Must |
| P1-OPS-07 | User lookup by mobile (any account) or name/email (owners and staff); disable / enable a login (API refuses it at once, Supabase session banned) and remove a resident's account so the number is free again; reason required, audited. Residents show as role + organization + phone only | Must |
| P1-OPS-08 | Announcements to owners (all or one plan, start/end); banner in the admin website until it ends or the owner closes it | Should |
| P1-OPS-09 | Owner invites: the operator invites an owner by email and/or mobile with a plan and end date; Supabase emails the invite (link opens the owner website signed in; the set-up page asks for a password); a copyable message for WhatsApp/SMS; resend, revoke (with reason). Set-up is matched on the login's own verified email or mobile and starts on the invited plan; existing owners are unaffected (ADR-042) | Must |
| P1-OPS-10 | Police verification review: the operator lists tenants' applications (badge for submitted ones), opens the details laid out like the state police portal with the photo and ID scan, files it on the portal by hand, then approves with the uploaded certificate or rejects with a reason; the resident is notified (ADR-043) | Must |
| P1-OPS-11 | Rent agreement registration: the operator lists submitted agreements (status filter, badge), opens both parts laid out for the state portal with every document, marks one in process, registers it by hand and uploads the registered agreement, or rejects it with a reason and who must fix it (owner or tenant); both are told (ADR-044) | Must |

Super Admin works on a separate website (`flatapp-ops`) with email + password; it never sees tenants' names, KYC, bills or documents (ADR-041).

---

## 7. Phase 2 — Resident app (Flutter Web, installable)

### 7.1 Onboarding (RES)

| ID | Requirement | Priority |
|---|---|---|
| P2-RES-01 | Admin invites a tenant with flat, full name (case-sensitive) and mobile number, plus start date, rent, deposit, payment day and grace when the flat has no lease (tenant + lease saved together); shares the login ID and password — ADR-050. A number used by an owner, another owner's resident or a different person is refused before saving with a clear message (409 `PHONE_IN_USE`, ADR-039) | Must |
| P2-RES-02 | Resident signs in with login ID (mobile number) + the password made by the server at the invite (ADR-050); no Google, email or SMS code for residents. Every 5th wrong try locks the number 15 min. One number = one person's account (ADR-039). Owners keep Google / email / phone code | Must |
| P2-RES-03 | One resident can be linked to more than one flat; a flat switcher appears | Must |
| P2-RES-04 | Primary resident adds family members (name, relation, mobile); each signs in the same way with their own mobile + password | Should |
| P2-RES-05 | Admin sees invite status: not signed in yet, joined, locked (15 min), revoked (invites never expire) | Must |
| P2-RES-06 | Moving out removes app access to that flat immediately, closes the invites and signs the resident out (login page: "Your access to the flat has ended", ADR-039) | Must |

**AC**
- A phone number not invited by any organization sees "Ask your owner for an invite".
- OTP: 6 digits, valid 10 minutes, max 5 attempts.

### 7.2 Home, bills and payments (RBL)

| ID | Requirement | Priority |
|---|---|---|
| P2-RBL-01 | Home: hero card "₹total due · due by <date>" with Pay now (whole balance, oldest bill first); overdue → "₹X overdue since <date>" in the danger style; nothing due → "All paid ✓", last receipt and "Next rent ₹X on <date>"; "Rent ₹X · due on the Nth"; latest notices, open complaints | Must |
| P2-RBL-02 | Bills list (Unpaid / Paid / Overdue tabs), bill detail, PDF download | Must |
| P2-RBL-03 | Pay in app with Razorpay (UPI, card, net banking) into the owner’s own Razorpay account (ADR-030); each bill in Bills has Pay now; without the owner’s Razorpay (ADR-037): Pay now on each bill and the deposit opens the owner’s UPI ID + QR; the resident uploads the screenshot with the 12-digit UTR and amount (one bill per screenshot); the bill shows "Paid ₹X · waiting for owner" until the owner approves (payment + receipt recorded) or rejects with a reason (resident sees it and can upload again) | Must |
| P2-RBL-04 | Partial payment if the organization allows it (at least ₹500, unless it clears the balance); the server reads the amount due from the database | Should |
| P2-RBL-05 | Receipt shown and downloadable right after payment | Must |
| P2-RBL-06 | Payment history; deposit status | Must |

**AC**
- After a successful payment the bill shows PAID within 5 seconds (verify call), and stays correct even if the app closes mid-payment (webhook).
- Residents can only see bills of their own flats (RLS test).

### 7.3 Complaints (RCM)

| ID | Requirement | Priority |
|---|---|---|
| P2-RCM-01 | Raise complaint: category, description, up to 5 photos, preferred visit time | Must |
| P2-RCM-02 | Track status; chat thread with admin (live updates) | Must |
| P2-RCM-03 | Rate 1–5 after resolution; reopen if not fixed | Must |

### 7.4 Notices, notifications, documents, lease (RNT)

| ID | Requirement | Priority |
|---|---|---|
| P2-RNT-01 | Notices feed with read status | Must |
| P2-RNT-02 | Push notifications: new bill, payment received, due reminder, notice, complaint update | Must |
| P2-RNT-03 | In-app notification centre with unread badge (live) | Must |
| P2-RNT-04 | View agreement, receipts, notices; upload own ID/police verification for admin review. The dashboard shows the KYC stage: not done / under review / rejected + reason / verified; changing an approved KYC warns and goes back to review (ADR-036) | Should |
| P2-RNT-05 | Lease info: dates, rent, deposit; request renewal or give notice to vacate | Should |
| P2-RNT-06 | Language: English, Hindi, Marathi | Should |
| P2-RNT-07 | Delete account (soft delete, anonymised after 30 days) | Must |
| P2-RNT-10 | Police verification: the main tenant fills a 4-step application (personal, present / previous / permanent address, family members, photo + ID scan; ID number kept as last 4 only), sees its status, edits and resubmits a rejected one and downloads the certificate (ADR-043) | Must |
| P2-RNT-11 | Rent agreement: the main tenant sees the terms the owner sent, adds their details, witness 2 and documents (Aadhaar, PAN, photo, address proof; ID numbers kept as last 4 only), submits, fixes a part sent back to them, and downloads the registered agreement. The owner's documents are never shown (ADR-044) | Must |

### 7.5 Admin additions in Phase 2

| ID | Requirement | Priority |
|---|---|---|
| P2-ADM-01 | Resident invite management screen | Must |
| P2-ADM-02 | Lease request inbox (approve / reject with note) | Should |
| P2-ADM-03 | Document review (approve / reject) | Should |
| P2-ADM-04 | Complaint chat from the admin side, live | Must |
| P2-ADM-05 | Notices also sent as push to app users | Must |
| P1-ADM-12 | Police verification list for the owner: flat, tenant, phone, status, read-only details, Download once the certificate exists; a menu badge for certificates not yet downloaded. No approve/reject (ADR-043) | Must |
| P1-ADM-13 | Rent agreement: the owner applies for a flat with an active tenant (terms prefilled from the lease; owner details, witness 1 and property documents saved once and reused), edits or cancels while waiting for the tenant, fixes what is sent back, follows the status (menu badge) and downloads the registered agreement (ADR-044) | Must |

---

## 8. Phase 3 — Gate security and operations

### 8.1 Guard app (GRD)

| ID | Requirement | Priority |
|---|---|---|
| P3-GRD-01 | Guard login by OTP; assigned to one or more properties | Must |
| P3-GRD-02 | Shift start / end | Should |
| P3-GRD-03 | New visitor: name, phone, photo, flat, purpose (GUEST/DELIVERY/CAB/SERVICE) | Must |
| P3-GRD-04 | Approval request to residents; result shown live | Must |
| P3-GRD-05 | No answer in 60 s → NO_RESPONSE; guard can call resident or override with a reason | Must |
| P3-GRD-06 | Visitor exit entry; visitor log | Must |
| P3-GRD-07 | Verify pre-approved pass by OTP or QR scan | Must |
| P3-GRD-08 | Daily help check-in / check-out by pass code | Must |
| P3-GRD-09 | Parcel entry with photo; resident collects with OTP | Must |
| P3-GRD-10 | Vehicle in/out log | Should |
| P3-GRD-11 | Patrol: scan QR at checkpoints | Could |
| P3-GRD-12 | Works offline: entries saved locally and synced; no duplicates after sync | Must |
| P3-GRD-13 | SOS alert full-screen with siren; acknowledge button | Must |

**AC**
- Approval appears on the guard screen within 2 seconds of the resident's tap (online).
- 50 entries made offline sync in under 10 seconds once online; re-sync creates no duplicates.
- Offline entries are flagged "manual – not approved" for admin review.
- UI usable with one hand: buttons ≥ 56 dp, text ≥ 16 sp.

### 8.2 Resident additions (RGT)

| ID | Requirement | Priority |
|---|---|---|
| P3-RGT-01 | Approve / reject visitor from a pop-up notification | Must |
| P3-RGT-02 | Create guest pass (OTP + QR), valid for a date/time window and number of uses | Must |
| P3-RGT-03 | Daily help: add, link to flat, see attendance | Should |
| P3-RGT-04 | Parcels at gate list | Must |
| P3-RGT-05 | SOS button (hold 3 s) alerts guards, admin, emergency contacts | Must |
| P3-RGT-06 | Amenity booking | Could |
| P3-RGT-07 | Submit meter reading with photo | Should |

### 8.3 Operations for admin (OPR)

| ID | Requirement | Priority |
|---|---|---|
| P3-OPR-01 | Sub-admins: invite by email, set permissions and properties | Must |
| P3-OPR-02 | Guards: create, assign properties, deactivate | Must |
| P3-OPR-03 | Staff register, attendance, monthly salary (recorded as expense) | Should |
| P3-OPR-04 | Vendor directory; assign complaints to staff or vendor (vendor notified by SMS) | Should |
| P3-OPR-05 | Vehicles and parking slots per flat | Should |
| P3-OPR-06 | Electricity meter readings per flat: sticker + photo fills in flat and reading (the owner confirms, or types it); units × price per unit becomes an ad hoc bill for the tenant; first reading and changed meter bill nothing; last reading kept per flat (ADR-049, built 2026-12-20) | Must |
| P3-OPR-07 | Shared bills split across flats (equal, by sq ft, or by occupants) → invoice lines | Must |
| P3-OPR-08 | UPI AutoPay mandate for monthly rent | Should |
| P3-OPR-09 | Rent agreement from template + e-sign | Should |
| P3-OPR-10 | Move-in / move-out checklist with photos and charges, feeding the settlement | Should |
| P3-OPR-11 | Automatic yearly rent increase on lease anniversary | Should |
| P3-OPR-12 | Amenities and booking approval (no overlapping bookings) | Could |
| P3-OPR-13 | Gate reports: visitors, daily help attendance, parcels, SOS history | Must |

---

## 9. Pricing and feature gating

Price per flat per month, billed yearly (2 months free) or monthly.

| Plan | Price | Flat limit | Includes |
|---|---|---|---|
| Free | ₹0 | 25 | P1 core: properties, flats, occupants, leases, manual invoices, offline payments, complaints, notices (no SMS/WhatsApp), 1 admin |
| Basic | ₹9 | 150 | All of Phase 1 + automatic invoices, Razorpay links, reminders, reports, 500 messages/month; resident app (P2) |
| Pro | ₹19 | Unlimited | + Guard app, visitors, passes, parcels, SOS, daily help, staff, vendors, parking, 2,000 messages/month, sub-admins |
| Premium | ₹29 | Unlimited | + Meter and shared billing, AutoPay, e-sign, checklists, amenities, priority support, 5,000 messages/month |

- Gating is enforced on the backend (`@RequiresFeature`) and hidden in the UI.
- New organizations get a 14-day Pro trial, then fall back to Free unless they subscribe.
- Add-ons: message packs, extra storage, data migration, on-site setup.

---

## 10. Non-functional requirements

| Area | Requirement |
|---|---|
| Security | Tenant isolation by RLS + backend filter; no app writes directly to the database; secrets only on the backend / Vault |
| Privacy | India DPDP Act: consent text at sign-up, data export on request, deletion within 30 days; only last 4 digits of ID numbers |
| Performance | API p95 < 300 ms; list screens < 1 s for 1,000 rows; dashboard < 2 s |
| Availability | 99.5% monthly; daily backups + point-in-time recovery |
| Money integrity | No duplicate invoices/payments; every money change in the audit log; totals always reconcile |
| Offline | Guard app fully usable offline for 24 hours |
| Devices | Resident/guard apps: Chrome on Android 8.0+, Safari on iOS 16.4+; admin website on latest Chrome, Edge, Safari, Firefox; usable at 1280 px and on tablets |
| Accessibility | Text scaling up to 130% without broken layout; colour is never the only signal |
| Localisation | English at launch; Hindi and Marathi in Phase 2 |
| Observability | Errors in Sentry; failed jobs visible to Super Admin; alert on invoice job failure |

---

## 11. Integrations (summary — details in the System Design)

| Service | Used for | Phase |
|---|---|---|
| Supabase | Database, Auth (email, phone OTP, MFA), RLS, Data API, Realtime, Cron, Queues, Vault | 1 |
| Supabase Storage | Documents, photos, bills (ADR-024) | 1 |
| Razorpay | Payment links, in-app checkout, webhooks, Route payouts, AutoPay | 1 / 2 / 3 |
| SMS Gateway for Android (cloud) | Sign-in codes (Supabase Send SMS hook), SMS reminders, payment links and invites (ADR-031) | 1 / 2 |
| WhatsApp Cloud API | Bills, reminders, notices | 1 |
| Firebase | Cloud Messaging (push), Hosting (all three web apps) | 1 / 2 |
| Resend or Amazon SES | Auth emails | 1 |

---

## 12. Release plan

| Milestone | Contents | Exit criteria |
|---|---|---|
| **M0 – Foundations** (2 weeks) | Repos, Supabase project + migrations, auth + token hook, Spring skeleton, Flutter monorepo, CI/CD, storage bucket | Owner can sign up, verify email, finish onboarding on staging |
| **M1 – Phase 1 core** (6 weeks) | PROP, OCC, BILL, PAY (offline), EXP, CMP | Invoices generate automatically on staging for test data; all P1 Must AC pass |
| **M2 – Phase 1 complete** (4 weeks) | Razorpay links + webhooks, NOT, RPT, SET, OPS | 5 pilot owners using it for one full billing cycle |
| **M3 – Phase 2** (8 weeks) | Resident app, push, Realtime chat, in-app payments, admin additions | Resident web app live for pilot properties; ≥ 40% of pilot residents activated |
| **M4 – Phase 3** (10 weeks) | Guard app, gate features, operations, utilities, AutoPay | 2 pilot properties run the gate on the app for 2 weeks with no paper register |

Durations assume 2–3 developers and are estimates.

---

## 13. Definition of done (every requirement)

- Acceptance criteria pass in automated tests (unit, integration or Flutter integration).
- RLS and tenant-isolation tests pass for any new table or endpoint.
- API documented in OpenAPI; Dart client regenerated.
- Works on staging with seed data; reviewed by a second developer.
- Errors reported to Sentry; no new Supabase Security Advisor warnings.

---

## 14. Assumptions and open questions

| # | Item | Status |
|---|---|---|
| 1 | Customers are individual flat owners/landlords renting out flats (not housing-society committees) | Assumed |
| 2 | Rent is collected into each owner's own bank account through Razorpay Route | Assumed — confirm with Razorpay onboarding |
| 3 | File storage is Supabase Storage, not Cloudflare R2 | Decided 2026-12-05 by the owner (ADR-024) |
| 4 | GST on rent invoices for commercial units | Open — needed before Premium launch |
| 5 | SMS DLT registration of sender ID and templates | To do before Phase 1 go-live |
| 6 | Exact plan prices and message quotas | Proposed — validate with pilot customers |
| 7 | iOS app | After the Android app (ADR-045) |
