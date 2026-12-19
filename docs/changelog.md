# Changelog

> **Living doc.** Every merged PR adds a line under **[Unreleased]** in the right group, with its requirement ID from [PRD.md](PRD.md) (e.g. `P1-BILL-03`). On release, rename `[Unreleased]` to the version + date and start a new empty `[Unreleased]`.
>
> Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) · Versioning: [SemVer](https://semver.org/) — `0.x` until Phase 1 goes live, `1.0.0` = Phase 1 production.
> Groups: Added · Changed · Fixed · Removed · Security · Database (migration numbers from [database.md](database.md)).

## [Unreleased]

- ADR-046: owners can sign in with email and password again, next to Google and mobile number.
- The owner website's first screen has three logins: Owner / admin, Resident and Operator (opens the operator website; not shown in the phone app).
- ADR-041: the operator website asks only for a password, no email.
- ADR-048, web first: owner, tenant and operator websites rebuilt in React Native Web (`app/`) on Supabase Edge Functions (`supabase/functions/`) and the new Supabase project; same pages, rules and addresses as before. Database migrations 0026–0028. The Android app waits.
- Fixed: the owner menu badges (overdue, complaints, payments to approve) never showed, because the count asked for a column that does not exist.
- Docs: `docs/FEATURES-AND-FLOWS.md`, every built feature and flow of all apps in plain English, written from the code, with a list of what is not built.
- Docs: proposed plan to move the apps to React Native and the API to Supabase Edge Functions on the new Mumbai project, `plans/react-native-supabase.md`. Nothing converted yet.
- P1-AUTH-01, P1-AUTH-04 (ADR-047): owners no longer need an invitation. Any Google or mobile login can set up an organization on the FREE plan; an open operator invite still pre-fills the name and sets its plan. "By invitation only" and `INVITE_REQUIRED` are gone. Deployed 2026-12-18 (API, owner and operator websites); app 1.0.0 (4) built. Tests: OwnerInviteGateTests, onboarding_screen_test.
- MOB-05: privacy policy page for Google Play, `frontend/apps/resident_app/web/privacy.html` (served at `/privacy.html` on the resident website). Deployed 2026-12-16.
- MOB-05 (first part): release builds of roomsOne are signed with the upload key in `D:/dev/keys` instead of the debug key, and stop when the key or the server addresses are missing; `build-release.cmd` makes the bundle and the APK. Version 1.0.0 (2) for the internal test on Google Play.
- P1-AUTH-03 (ADR-046): the login page is shorter, in the app and on the owner website: owners sign in with Google or a mobile number (SMS code); email + password, sign-up, "Forgot password?" and the legal line are gone. Invited owners no longer choose a password. The resident login is unchanged. Fixed: "Resend" and "Use another number" ran off narrow screens. Test: resident_login_tab_test.
- MOB-03 (owner side): the owner's screens follow the same phone design, in the app and in the owner website on a phone: tabs Home, Flats, Bills, Complaints, More with counts (Bills counts payment screenshots to approve), Flats/Properties and Invoices/Payments switch at the top, search in a dialog, two flats or more per line in the building view, buttons of a page inside the page, last six months in the chart. Larger screens keep their layout. Tests: owner_screens_test (every owner screen, tab and form at 320–600 px and 1280 px, 100 % and 130 % text; back button, keyboard, no internet, touch targets).
- Fixed (owner website): the flat's Payments tab and the expenses list were cut off with waiting screenshots or an attached bill; names in "Top overdue flats" were squeezed to two letters per line; a waiting payment showed its month as 2026-11.
- MOB-03 (tenant side): phone design below 700 px, in the app and in the resident website on a phone: title bar, bottom tabs (Home, Bills, Complaints, Notices, More) with counts, bills and payments as cards, full-screen forms with the button above the keyboard, 48 px touch targets, pull to refresh, "no internet" with Retry, Android back goes to the parent page first. Police verification texts translated to Hindi and Marathi. Larger screens keep their layout; the owner's side follows. Tests: `mobile_app/test/tenant_screens_test.dart` (19 pages × 5 widths × 2 text sizes × 3 languages, back, keyboard, offline, touch targets).
- Fixed (resident app): going straight from one bill, payment or complaint to another kept showing the first one; a page that failed to load also raised a second, unhandled error.
- MOB-01, MOB-02 (ADR-045): Android app roomsOne, foundation (`frontend/apps/mobile_app`): one login, the role opens the tenant's or the owner's screens; camera / gallery / files, PDF viewer, share sheet, phone, WhatsApp and UPI links; bundled Poppins; saved language; no phone backup of app data. Websites unchanged: `main.dart` of admin_web and resident_app now only starts `app.dart`. Phone design, push and release follow. Test: rooms_one_app_test.
- Fixed P2-RES-01 / P1-PROP-05: "Invite tenant" saved a tenant without a lease, so the flat stayed Vacant, no rent was billed and the rent agreement could not find it. Invite tenant now uses the Add occupant form and asks the rent details when the flat has no lease. A tenant already saved without one shows "Lease missing" (building, flat list, flat page) with **Add lease**; Add occupant there adds the lease, not a second tenant; Apply for rent agreement lists the flat and asks for the lease first. No API or database change. Test: invite_lease_test.
- Fixed P1-OCC-02: the first bill shown in Add occupant was a part month; it is the full month the server bills (ADR-040).
- P1-ADM-13, P2-RNT-11, P1-OPS-11 (ADR-044): rent agreement. The owner applies for a flat (terms prefilled from the lease; owner details, witness 1 and property documents saved once), the main tenant adds their details, witness 2 and documents, the operator registers it on the state portal and uploads the agreement, or sends it back naming who must fix it. Both download it once registered; menu badges in all three apps. Migration 0025 (✅ prod 2026-12-12). Tests: RentAgreementControllerTests, RentAgreementLocalDbTests, `0025_rent_agreements.test.sql`, agreement_test in admin, resident, ops and ui_kit.
- Fixed (all apps): checkboxes and list rows inside a card had no visible hover or ripple; `AppCard` now holds its own Material.
- P2-RNT-10, P1-ADM-12, P1-OPS-10 (ADR-043): police verification. The main tenant applies in the resident app (personal info, 3 addresses, family, photo + ID scan), the operator reviews it, files it on the police portal, then approves with the certificate or rejects with a reason (resident notified, can resubmit). Owners see status, details and Download, with a badge for new certificates. The old KYC police fields are gone from the apps. Migration 0024. Tests: PoliceVerificationControllerTests, pgTAP 0024, police_test (resident, admin), ops_test.
- Ops 2026-12-09: production data wiped at the owner's request (`supabase/oneoff/20261209_wipe_keep_operator.sh`): all organizations, owners, residents, files and logins removed; Super Admin login and plans kept.
- P1-OPS-09 (ADR-042): owners join by invitation only. Operator site: Owner invites (email and/or mobile, plan, valid till; email via Supabase, copy message, resend, revoke). Owner website: set-up only for an invited login (matched on its own email / mobile), starts on the invited plan; others see "by invitation only"; invite-email owners choose a password. Migration 0023. Tests: OwnerInviteGateTests, AccountControllerTests, OpsControllerTests, onboarding_screen_test, ops_test.
- P1-AUTH-06 / ADR-041 amendment: the operator website signs in with email + password only; the authenticator setup and code pages are gone and the API no longer requires `aal2` for the Super Admin.
- P1-OPS-01..08 (ADR-041): operator website https://flatapp-ops.vercel.app (`apps/ops_web`) for the Super Admin: email + password + authenticator (set up on first sign-in); dashboard, organizations with search and filters, organization detail (contacts, plan + valid till, usage vs limits, suspend/reactivate with a reason, who · what · when), users & support (disable / enable a login, remove a resident account), announcements, plans, failed jobs. Owners see live announcements as a banner on every admin page and can close them. The old `/ops` page left the admin site. First operator: `supabase/oneoff/20261209_first_super_admin.sh`. Tests: ops_test.
- P1-OPS-05..08 (ADR-041), backend: `/ops/dashboard`, `/ops/organizations?q=&plan=&status=` (owner email/phone search), `/ops/organizations/{id}` + `/activity`, suspend/reactivate with a reason, `/ops/users?q=` lookup, disable / enable a login and remove a resident's account (number free again), `/ops/announcements` CRUD and `POST /announcements/{id}/dismiss`. A disabled or removed login gets 403 `ACCOUNT_DISABLED` on every call. Database: migration 0022 `super_admin` (✅ prod 2026-12-09). Tests: OpsControllerTests, pgTAP 0022.
- P1-BILL-04 / P1-OCC-06 (ADR-040): no day maths in bills. The resident pays exactly the rent the owner typed: the move-in month in full (due on the move-in day when that is after the payment day), then the full rent on the payment day every month. Move-out makes no pro-rated final bill: issued bills stay, unpaid bills for later months are cancelled.
- P1-BILL-01 (ADR-040): a new monthly charge (maintenance, parking…) whose month already has its rent bill is billed at once as its own bill with Pay now on the resident side; from the next month it is a line on the rent bill. The "Bill this month now?" question is gone. A new lease's maintenance/water are on its first bill.
- Security P2-RES-02 (ADR-039): a person invited with a number that already had another person's resident account signed in **as that person**. Login now uses an existing account only when the typed name matches the name it signed in with; otherwise "Name or mobile number is not right" (counts as a wrong try).
- Fixed P2-RES-01 (ADR-039): "number already used" appeared only at the resident's login. Invites now refuse a number used by an owner/admin, by another owner's resident, or by a different person in your properties, with a clear message, before the tenant is saved (`POST /invites/check`; Add tenant, Onboard tenant and Resident app → Invite). Onboarding no longer drops a failed invite silently. Owner sign-up ignores deleted accounts' numbers and says why a number is taken.
- P2-RES-06 (ADR-039): move-out closes the tenant's invites; a signed-in resident with no flat is signed out and the login page says "Your access to the flat has ended…". Tests: InviteRulesTests, login_screen_test.
- P2-RBL-03 (ADR-038): the payment screenshot is read by OpenAI on the server: UTR and amount fill in (editable), the resident sees what was read or "Couldn't read"; the owner's To approve card shows "Screenshot verified ✓" or warnings (couldn't verify, not successful, UTR/amount changed by resident, paid to another UPI ID, older than 7 days). Needs `OPENAI_API_KEY` on Render; without it residents type the details.
- P2-RBL-03 / P1-PAY-01 (ADR-037): pay by UPI + screenshot, no gateway. Admin: UPI QR image in Settings → Billing; Payments → "To approve (N)" and the flat's Payments tab list screenshots with View / Approve (records a UPI payment + receipt, reference = UTR) / Reject with reason. Resident: Pay now on every bill, charge and the deposit opens the UPI ID (copy), QR and "Open UPI app", then screenshot + 12-digit UTR + amount; the bill shows "Paid ₹X · waiting for owner", or the owner's reason and Pay now again. Database: migration 0021 `payment_proofs`.
- Fixed P1-OCC-04: Approve/Reject KYC showed "Something went wrong": the notification used type `KYC`, which `notifications_type_check` refuses, so the whole decision rolled back. It now uses `DOCUMENT`; `NotificationTypeTests` checks every `notifyUser` type against the migration.
- P2-RNT-04 / P1-OCC-04 (ADR-036): one KYC decision per tenant. Admin: Approve KYC / Reject KYC (reason required) on the tenant page, "KYC to review" filter on Occupants, KYC tab lists tenants waiting; per-document review removed. Resident: dashboard + profile show Complete your KYC / under review / rejected + reason + Fix now / KYC verified ✓; changing an approved KYC warns first and sends it back to review; in-app notification on the decision. Database: migration 0020 `kyc_review`.
- Ops (owner decision 2026-12-08): production data wiped to start from zero: all organizations, logins, properties, flats, tenants, invites, logs and files (`supabase/oneoff/20261209_wipe_all_data.sql` + Storage API). Plans and pricing kept.
- P2-RES-02 (ADR-033): the admin login page's **Resident** option now signs in with full name + mobile + PIN (no Google). On success the resident app opens already signed in (refresh token handed over once in the URL fragment, removed at once). Test: resident_login_tab_test.
- P2-RES-01/02/04/05 (ADR-033): residents sign in with **full name + mobile number + a 4-digit PIN** from the owner; Google, email and SMS-code sign-in removed from the resident app. Invite form: flat, full name (case-sensitive), mobile; the PIN is shown once with Copy / WhatsApp; **Reset PIN** replaces Resend; invites no longer expire. 5 wrong tries lock the number 15 minutes, 20 until Reset PIN. Family members get their own PIN. `POST /resident/login` (public), `POST /invites/{id}/reset-pin`; invite and family answers include `pin`. Database: migration `20261209090000_resident_pin_login` (`resident_invite_pins`, no app access). Old resident logins switched off once (`supabase/oneoff/20261209_resident_start_fresh.sql`). Render: `RESIDENT_LOGIN_SECRET`. Tests: InviteRulesTests, ResidentLoginControllerTests, login_screen_test, invite_pin_test, pgTAP 0019.
- P1-SET-05: white-label branding. Settings → Organization → Branding (owner only): brand name + logo upload (PNG/JPG ≤ 2 MB). Shown in the admin and resident sidebar and browser tab (from `GET /me` → `organization.brand`, `logoUrl`), the invoice, receipt, settlement and report PDFs (logo left of the name) and the Razorpay checkout. `PUT /organization` takes `brandName`, `logoKey`; `PUT /settings` no longer takes `logoKey`. Database: migration `20261208090000_branding` (`org_settings.brand_name`). Tests: BrandingTests, PdfTests, app_shell_layout_test.
- Fix (all apps): every edit and delete (PUT / DELETE → 204 No Content) saved on the server but the app then crashed on the empty answer (`'' as Map`), so dialogs stayed open, pages didn't refresh and a second click got 404. `ApiClient` now treats a body that isn't JSON as success; test `packages/core/test/api_client_test.dart`.
- P1-PROP-03: deleting a block now deletes its flats too (owner decision 2026-12-08); refused while any of its flats has a tenant, naming those flats (`BLOCK_HAS_TENANTS`).
- Fix (P1-OPS-01): API deploys failed with `EMAXCONNSESSION` (Supabase session pooler allows 15 clients; old + new instance overlap during a deploy). Render `DB_URL` now uses the transaction pooler (port 6543, `prepareThreshold=0`); the code only uses transaction-scoped `set_config`, so nothing else changes.
- Fix (P2-RES-01): resident invite links (SMS + admin "invite link") pointed to http://localhost:5001 in production; `APP_RESIDENT_APP_URL` is now https://flatapp-resident.vercel.app on Render and in `render.yaml`.
- P1-PROP-03/04/09: property page: ⋮ on each block (Rename; Delete only when it has no flats, else "Move or delete its flats first") and on each flat (Edit; Delete, refused for occupied flats) — new `PUT /blocks/{id}`, `DELETE /blocks/{id}`. "Add flats" simplified: block, floors, ground floor and one row of 1RK / 1BHK / 2BHK / 3BHK / 4BHK / Shop counters for every floor, a live preview with each flat's number, and a pencil to give one floor its own layout (the total-flats box that had to match is gone).
- P1-PROP-09: "Add flats" on the property page creates a whole building at once (floors, flat types per floor, ground floor, existing or new block; numbers already used are flagged; all or nothing via `POST /properties/{id}/flats/bulk`); flats shown as a building view, top floor first.
- P2-RES / P2-RBL / P2-RNT: resident web matched to the RW* design again (`frontend/updated resident ui`): FlatDesk brand; menu badges (unpaid bills, open complaints, unread notices); "Your owner" card with owner name + phone (new `GET /resident/owner`); Dashboard = 4 tiles (total due, monthly rent + maintenance, deposit, paid this year + bills paid on time), rent-paid chart beside Unpaid bills with one Pay button, notices / complaints / lease; monthly record kept below.
- P2-RBL-03..06: Pay page `/pay` (everything due · one bill · other amount ≥ ₹500; UPI / Card / Net banking passed to Razorpay as prefill; summary) and Receipt page `/payments/:id` (balance before / after, still due, PDF); every pay path ends on the receipt page. Payments: "Download all receipts" (ZIP, new `GET /resident/flats/{flatId}/receipts.zip`), rows open the receipt, PDF column no longer clipped.
- P2-RNT-01: resident Notices show "2 hours ago / Yesterday" and "<owner>, owner". Notice categories (design chips + filter) postponed: they need a migration on the hosted DB.
- P2-RES: My lease adds Maintenance, "X of Y months", "N% on renewal", Rent agreement download (owner-uploaded AGREEMENT document). Fix: dashboard chart crashed on one-time charges (no period).

- P1-OCC: Occupants page redesigned: compact list (name, flat, rent + payment day, this month, deposit due, KYC) with search and status filter; the selected tenant's profile (details, police verification, documents) opens beside the list, first tenant by default (dialog on narrow screens). Fix: debug-only setState warnings on the page loader and Flats page.

- P1-OCC-01/02: "Add occupant" now takes the rent terms (vacant flat, lease start/end, rent > ₹0, deposit, payment day 1–28, grace 0–15, defaults from Settings) with a live "Rent ₹X due on the Nth · first bill ₹Y on <date>" preview. `POST /occupants/onboard` saves occupant + lease + deposit in one transaction (all or nothing). An occupied flat's "Add occupant" adds a family member as before.
- P1-BILL-03: first bill right after a lease is created (billing listens to `LeaseCreated` after commit), using the same per-lease code as the nightly job, so a month is never billed twice; a lease starting in the future gets no bill yet (ADR-032).
- P1-BILL-01/05: one "Add charge" dialog on the flat page: one-time (ADHOC bill now) or monthly (flat charge from a chosen month; "Bill this month now?" when that month is already billed). Issued bills are never edited.
- P2-RBL: deposit "Pay now" (`/resident/leases/{id}/deposit/checkout|verify`, webhook notes `deposit_id`); recorded as a DEPOSIT payment that raises deposits.received, never rent. Migration 0017: `payments_gateway_deposit_uq` so a repeated webhook cannot record a deposit twice; deposit payments notify the resident.
- P2-RBL-01: resident dashboard: total due + Pay now (or "Online payment isn't set up" when the owner has no Razorpay), "To pay" list (each bill with its lines, one-time charges by description, the unpaid deposit, own Pay now, Pay all), totals Paid this year / Pending / Overdue / Deposit (Pending and Overdue never overlap), and a monthly record per year (Month · Billed · Paid · Balance · Due date · Paid on · Status · Receipt; Paid late shows "late"). Dashboard and Bills reload live on new bill / payment notifications.
- Owner view: this month's status and deposit on Occupants cards and the flat page; the same monthly record on the flat page.
- Fix: "Paid this year" counted reversals as money paid; move-out paid dues from the deposit could include an earlier tenant's bills of the same flat.

- P1-OCC-01: "Add occupant" is now short (flat, full name, 10-digit mobile, email) and sends a resident-app invite; the tenant fills the rest through KYC. Editing no longer wipes KYC details the tenant filled in.
- P2-ADM-01: "Invite tenant" takes a typed name, 10-digit mobile and email for a flat (reuses the occupant if one matches, else adds them).
- Fix: flat page was blank for any flat with a deposit (deposit came back as one record, the page expected a list).
- P2-RES: resident Payments page lists every payment, deposit and refund (receipt PDF when issued).

### Added
- Admin Flats page (`/flats`, 2026-12-06): all flats of all properties in one table (flat, property, type, occupant, dues, status) with All / Occupied / Vacant and search — the sidebar link used to show "no routes for /flats".
- Reminder days per flat (P1-NOT-04, 2026-12-06): Flat page → "Reminder days" → Change (e.g. `-1, 0, 5`); empty = Settings → Billing rules. Migration 0016 `flats.reminder_offsets`; the daily reminder job uses each flat's own days; `PUT /flats/{id}/reminders` takes `offsets`. Test: ReminderDaysTests.
- Resident web rebuilt to the `Resident - UI` mockups (P2-RBL-01/02/06, P2-RCM-02, P2-RNT-01, 2026-12-06): AppShell sidebar + top bar, new dashboard, Bills table with bill panel, new Payments & deposit page, Complaints with status steps and chat side by side, Notices card grid, My lease page; deployed to Vercel at https://flatapp-resident.vercel.app (API CORS and Supabase redirect list updated; admin "Continue with Google" for residents links there).
- SMS through the SMS Gateway for Android and phone sign-in (P2-RES-02, ADR-031, 2026-12-06): `SmsGateway` (Basic auth, E.164, https only, timeouts, no secrets or codes in logs) replaces Twilio for every SMS; Supabase "Send SMS" hook endpoint `POST /api/v1/webhooks/supabase/send-sms` (Standard Webhooks signature, 5-min replay window, 30 s / 5-per-hour per phone); "Mobile" sign-in on the resident login and "Sign in with mobile number" on the admin login (Supabase makes and checks the code). Tests: gateway success / wrong credentials / 5xx / timeout / missing config, hook signature / replay / missing secret / bad phone / rate limits / gateway failure, Indian mobile → E.164.
- Rent terms and paying the owner (P1-OCC-02, P1-BILL-03/07, P2-RBL-01/03/04/05, ADR-030, 2026-12-06): lease form "Rent & payment" (rent, payment day, grace days, fixed maintenance / water; changes apply from the next bill); "Rent ₹X due on the Nth" on flat detail and Occupants; bill job uses each lease's payment day and copies its grace to the bill; owner connects their own Razorpay in Settings (secrets in Vault, per-org webhook `/webhooks/razorpay/{orgId}`); resident Home hero card (due by / overdue since / All paid ✓ + last receipt + next rent) with Pay now for the whole balance, spread oldest bill first (`POST /resident/flats/{id}/checkout|verify`); Pay now on every unpaid bill; part payments at least ₹500; receipt screen (receipt no., amount, method, reference, new balance, PDF); UPI fallback with a `upi://pay` link. Tests: bill job twice → one invoice (dev DB), UNPAID→OVERDUE after due + grace, PARTIAL balance, oldest-first split, ₹500 minimum, bad webhook signature rejected; pgTAP 0011 already covers resident A not reading B's bills.
- `supabase/demo/demo_resident.sql`: dev-only resident demo for one tenant (invite, family invites, complaint chat, notifications, notice read, lease-renewal request); run before and after the resident signs in.
- `supabase/demo/demo_30_tenants.sql`: dev-only demo data for one organization (Rutej Park: 36 flats, 30 tenants, Sep–Dec 2026 bills and payments, expenses, complaints, notices). Never run on prod.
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
- **Performance (ADR-035)** API kept awake (Supabase Cron ping every 10 min, no more ~50 s cold starts); instant loading screen and early connections in both `index.html`; smarter Vercel caching (updates show without Ctrl+F5, CanvasKit cached for a year); every page shows its last data at once and refreshes in the background; start-up no longer waits for the font.
- **P1-OCC-01** Occupants: a full-width list (name + mobile, flat + property, rent + payment day, status chips, call button) with no profile open by default; a row opens the tenant's own page `/occupants/:id` with Back, Call, Open flat and the full profile.
- **P1-PROP-06** Flats outside any block get a ⋮ on their card with **Delete all flats** (refused while a flat has a tenant); before, only real blocks had a delete.
- **P2-RES-02** Residents sign in with full name + mobile only (ADR-034): PIN removed from the invite, the invite dialog, both login pages and family members; Reset PIN and `POST /invites/{id}/reset-pin` removed; wrong tries lock the number 15 minutes (no permanent lock).
- **P1-AUTH-04** Onboarding shows who is signed in and a "Use another account" button: someone left signed in but not set up saw onboarding on their next visit with no way back to the login page.
- Twilio removed (ADR-031 supersedes ADR-010): `TWILIO_*` env vars replaced by `SMS_GATEWAY_URL/USERNAME/PASSWORD`, `SUPABASE_SMS_HOOK_SECRET`; `supabase/config.jsonc` enables the phone provider with the `send_sms` hook.
- Files moved from Cloudflare R2 to Supabase Storage (ADR-024): `FileService` signs Storage URLs with the secret key; AWS SDK removed; `R2_*` env vars replaced by `STORAGE_BUCKET`.

### Database
- 0015 `20261206130000_rent_terms_owner_razorpay.sql`: lease payment day + grace, bill grace, owner Razorpay key id + Vault functions, gateway unique index per bill.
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

### Changed
- P1-AUTH-04: onboarding no longer asks for invoice details (due day, prefixes, UPI); `POST /onboarding` takes `invoice` as optional and defaults to 5th / `INV` / `RCP` / no UPI. Owners change them in Settings → Billing rules. Test: `onboardWithoutInvoiceDetailsUsesDefaults`.
- P1-RPT-01: admin shell fills the whole window (no device frame; sidebar ≥ 1024 px, drawer below; 1600 px cap above 1920 px); dashboard KPIs in a responsive `KpiGrid` (4/3/2/1 per row), chart 2/3 + top overdue 1/3, chart 280 px, filter labels no longer clipped. Layout test at 4 window sizes.

### Fixed
- **P2-RNT-04** Resident profile: **Save details** gave no sign it worked (the saves did go through), so residents pressed it again and again. Now the button shows a spinner and cannot be pressed twice; a green "Details saved" appears; the form folds into a summary with **Edit details**, and the page scrolls to the documents. A wrong field off screen is scrolled to, with "Please fix the highlighted fields".
- **P2-RES-02** The admin login page's Resident sign-in opened `localhost:5001` (old local copy with Google sign-in): the web builds never got `RESIDENT_APP_URL`. It now lives in `frontend/.env.web` (`https://flatapp-resident.vercel.app`); both sites rebuilt and redeployed.
- `ui_kit` `loadPoppins()`: fetch the font with the browser's fetch instead of `NetworkAssetBundle` (dart:io), which threw on web and left admin and resident apps blank at startup.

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
