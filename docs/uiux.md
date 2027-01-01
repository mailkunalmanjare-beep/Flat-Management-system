# UI / UX

> **Living doc.** Update when a screen is added, a component changes, or a design rule is decided. Keep the **Screen status** table at the bottom current — it is the team's view of what is designed and built.
>
> Last updated: 2026-12-02 · Theme: **Soft Blue v1** (ADR-017) · Toolkit: Flutter (Material 3, custom theme) · Shared package: `frontend/packages/ui_kit` · Requirements: [PRD.md](PRD.md)

---

## 1. Theme: Soft Blue v1

Version 1 of the website (and later the apps) uses a **soft, light, card-based blue theme**: a pale blue-grey page, white rounded cards that float on soft shadows, one strong blue for the active or most important element, and line icons inside pale-blue rounded tiles.

What defines the look:

| Trait | Rule |
|---|---|
| Page | Pale blue-grey background; content sits in white cards, never on a bare page |
| Cards | Large radius (20–24), no borders, very soft blue-tinted shadow |
| Emphasis | **One** filled blue element per group — the active tile, the main KPI, the primary button. Everything else stays white |
| Icons | Thin line icons (1.5 px stroke) inside 40–48 px pale-blue rounded squares |
| Selected state | Card turns solid blue with white text and icon (like an "on" device tile) |
| Navigation in a page | Text tabs with a small dot or short underline under the active one; segmented pill control for periods (Today · Week · Month) |
| Charts | Pale-blue bars; the selected/current bar solid blue with a blue value bubble above it |
| Toggles | Small pill switches, blue when on |
| Buttons | Rounded rectangle, solid blue, soft blue glow; secondary = pale-blue fill with blue text; round arrow buttons for "go" actions |
| Typography | Geometric sans, semibold titles, small muted grey sub-labels |
| Density | Airy: generous padding (20–24 inside cards, 16–24 between cards) |

Rule from the theme that matters for this product: **money and status stay readable first.** The blue highlight goes to what needs action (overdue total, Pay now, Record payment), not to decoration.

## 2. Design tokens

### Colour

| Token | Value | Use |
|---|---|---|
| `color.primary` | `#3D7BF7` | Active tiles, primary buttons, selected tab, current chart bar, toggles on |
| `color.primaryDark` | `#2F66DB` | Pressed state, gradient end |
| `color.primaryGradient` | `#4F8BFF → #3D7BF7` (top-left → bottom-right) | Filled hero cards and the active tile only |
| `color.primarySoft` | `#EAF1FF` | Icon tiles, secondary buttons, selected row, segmented-control track |
| `color.primaryMuted` | `#C9DAFD` | Inactive chart bars, toggle track off-ring, dividers on blue |
| `color.background` | `#EEF2FA` | Page background |
| `color.surface` | `#FFFFFF` | Cards, sheets, dialogs |
| `color.surfaceAlt` | `#F6F8FD` | Nested panels inside a card, table header |
| `color.text` | `#1B2540` | Titles and body (deep navy, not black) |
| `color.textMuted` | `#8A94A6` | Sub-labels, captions, axis labels |
| `color.textOnPrimary` | `#FFFFFF` | Text/icons on blue |
| `color.border` | `#E3E8F2` | Inputs and table lines only (cards have no border) |
| `color.success` / `successSoft` | `#1E9E5A` / `#E6F6EE` | Paid, Approved, Resolved |
| `color.warning` / `warningSoft` | `#C27C0E` / `#FFF4E0` | Due soon, Partial, Pending |
| `color.danger` / `dangerSoft` | `#D93D3D` / `#FDECEC` | Overdue, Rejected, SOS |
| `color.neutral` / `neutralSoft` | `#6B7385` / `#EFF1F5` | Cancelled, Vacant, Closed |

Contrast: `text` on `surface` and white on `primary` both pass WCAG AA for normal text; `textMuted` is for secondary text ≥ 12 px only, never for amounts or status.

### Shape, shadow, spacing

| Token | Value | Use |
|---|---|---|
| `radius.xl` | 24 | Page-level cards, dialogs, bottom sheets |
| `radius.lg` | 20 | Tiles, KPI cards |
| `radius.md` | 14 | Buttons, inputs, icon tiles |
| `radius.sm` | 10 | Small chips inside cards, tooltips/value bubbles |
| `radius.pill` | 999 | Status chips, toggles, segmented control |
| `shadow.card` | `0 8 24 rgba(61,123,247,0.08)` | Every white card |
| `shadow.raised` | `0 12 28 rgba(61,123,247,0.30)` | Filled blue cards and primary buttons only |
| Spacing scale | 4, 8, 12, 16, 20, 24, 32, 48 | Card padding 20 (mobile) / 24 (web); grid gap 16 / 24 |
| Icon tile | 44 × 44 (web), 40 × 40 (mobile), icon 22 | Pale-blue square, radius 14 |

### Typography

| Token | Font | Size / weight | Use |
|---|---|---|---|
| `font.family` | **Poppins** (Latin) + **Noto Sans Devanagari** (Hindi, Marathi) | — | Bundled in the app; no runtime font download |
| `display` | Poppins | 32 / 600 | KPI numbers on hero cards (₹2,75,550) |
| `h1` | Poppins | 24 / 600 | Page title |
| `h2` | Poppins | 18 / 600 | Card title ("Collection by month") |
| `body` | Poppins | 14 / 400 | Default text, table cells |
| `bodyStrong` | Poppins | 14 / 500 | Names, amounts in lists |
| `caption` | Poppins | 12 / 400, `textMuted` | Sub-labels ("Flat B-302 · 2BHK") |
| `numbers` | Poppins, tabular figures | — | All money and counts, so columns line up |

### Dark mode
Not in version 1 of the website. Tokens are named by role, so a dark set can be added later (resident app, Phase 2).

## 3. Formats

| Thing | Format | Example |
|---|---|---|
| Money | ₹ + Indian grouping, 2 decimals in detail, 0 in lists and KPIs | ₹1,25,000 · ₹1,25,000.00 |
| Date | DD MMM YYYY | 05 Dec 2026 |
| Month (period) | MMM YYYY | Dec 2026 |
| Time | 12-hour | 7:42 PM |
| Phone | +91 98765 43210 | |
| Relative | "3 days overdue", "due in 2 days" | |
| Change vs last period | arrow + % in caption size, green up / red down for money in | ↑ 3.2% |

## 4. Status chips (`StatusChip`)

Pill shape, soft background + strong text colour + small dot. Colour is never the only signal — the label is always shown.

| Domain | Values → style |
|---|---|
| Invoice | UNPAID → warning · PARTIAL → warning · PAID → success · OVERDUE → danger · CANCELLED → neutral |
| Flat | VACANT → neutral · OCCUPIED → success · MAINTENANCE → warning |
| Complaint | OPEN → warning · IN_PROGRESS → primary (`primarySoft` bg) · RESOLVED → success · CLOSED → neutral · REOPENED → danger |
| Visitor (P3) | PENDING → warning · APPROVED → success · REJECTED → danger · NO_RESPONSE → neutral · INSIDE → primary |
| Message | QUEUED → neutral · SENT → primary · DELIVERED → success · FAILED → danger |

## 5. Components (`ui_kit`)

| Component | Look (Soft Blue v1) | Behaviour |
|---|---|---|
| `AppShell` | Page bg `background`. Left sidebar = white card (radius 24) with logo, icon + label nav items; active item = `primarySoft` pill with blue icon/text. Top bar: page title left; property switcher (pill), search, notification bell in a **solid blue rounded square** (like the bell in the reference), avatar right | Fills the whole window: no device frame or max width, 16 px gutters on `frame` colour. ≥ 1024 px: 260 px sidebar; < 1024 px: sidebar becomes a drawer opened by a menu button left of the top bar. > 1920 px: main column capped at 1600 px, left-aligned. Sidebar and page body scroll separately; top bar stays pinned |
| `KpiCard` | White card, icon tile top-left, caption label, `display` number, change % caption. **Hero variant:** blue gradient, white text, `shadow.raised` | Tap → filtered list. Max one hero KPI per row |
| `TileCard` | Square-ish card with icon tile, title, caption and an optional toggle or arrow (like the device tiles). **Selected variant** = solid blue | Used for properties, flats grid, quick actions |
| `ListRowCard` | Icon tile + title + caption + trailing round arrow button (`primarySoft`, blue arrow) | Settings lists, notices, reports list |
| `SegmentedControl` | Pill track `primarySoft`; selected segment white with blue text and short underline | Period filters: This month · Quarter · Year |
| `TextTabs` | Plain text tabs; active = `text` colour + blue dot under it; inactive = `textMuted` | Flat detail tabs, property switch on dashboard |
| `BarChart` | Rounded bars (radius 8) in `primaryMuted`; selected/current bar `primary` with blue value bubble above; month labels in caption | Billed vs collected, expenses by month (`fl_chart`) |
| `ProgressRing` | Thin blue ring on a pale track with the value in the centre | Collection rate %, occupancy % |
| `MoneyText` | Tabular figures; overdue amounts in `danger` | |
| `StatusChip` | See §4 | |
| `PrimaryButton` | Solid `primary`, radius 14, height 48, white 14/600 text, `shadow.raised` | One per screen region |
| `SecondaryButton` | `primarySoft` fill, blue text, no shadow | |
| `RoundArrowButton` | 40 px white (or `primarySoft`) circle with blue → arrow | "Open", "Go" on cards and promo banners |
| `PromoBanner` | Full-width blue gradient card, white title + caption, round white arrow button right | Upgrade plan, "Send reminders to 6 overdue flats" |
| `Toggle` | Small pill switch, blue when on | Reminders on/off, notification settings |
| `DataTablePage` | Table sits inside a white card (radius 24); header row `surfaceAlt`, no vertical lines, 56 px rows, row hover `primarySoft`; search pill + filter chips above; pagination as small round buttons | All list pages, Excel export button as `SecondaryButton` |
| `FormSection` | White card with h2 title; inputs height 48, radius 14, `border` colour, focus ring `primary` 2 px; labels above inputs | Sticky save bar (white card, blue Save) when dirty |
| `AvatarCard` | Round photo (or initials on `primarySoft`) centred, name, caption, blue "Edit profile" button | Profile, occupant header |
| `FilePickerTile` | Dashed `primaryMuted` border card with icon tile and "Upload" caption; progress bar blue | Storage signed-URL upload |
| `ConfirmDialog` | White radius-24 dialog; title states the consequence; destructive button `danger` | Reason field where the PRD requires it |
| `EmptyState` | Icon tile + one line + primary action, centred in the card | |
| `Toast` | White card with coloured left dot; errors stay until dismissed and show traceId | |
| `Skeleton` | Pale `primarySoft` shimmer blocks shaped like the cards | No spinners on lists |

## 6. Navigation

### Admin website (Phase 1)
```text
Sidebar
  Dashboard
  Properties ─ Flats ─ Flat detail (TextTabs: Overview · Lease · Charges · Invoices · Payments · Complaints · Documents · History)
  Occupants
  Billing ─ Invoices · Payments · Generate
  Expenses
  Complaints
  Notices ─ Messages log
  Reports
  Settings ─ Organization · Billing rules · Reminders · Subscription · Audit log
  (P2) Residents ─ Invites · Lease requests · Document review
  (P3) Gate ─ Visitors · Parcels · SOS · Guards
       Operations ─ Staff · Vendors · Parking · Meters · Shared bills · Amenities
       Users & permissions
```

### Resident app (Phase 2) — bottom nav
`Home · Bills · Complaints · Notices · More` in a white floating bar (radius 24); active icon in a blue rounded square. More: Documents, Lease, Family, Profile, Settings; P3 adds Visitors, Passes, Parcels, Daily help, Amenities. **SOS** (P3) = red round floating button on Home, hold 3 s.

### Guard app (Phase 3) — single home grid
Six large `TileCard`s (2 × 3): `New visitor · Verify pass · Daily help · Parcels · Vehicles · Patrol`; the most used ("New visitor") is the blue tile. Persistent sync indicator and SOS banner on top.

## 7. Key screen specs (website v1)

### Dashboard
```text
┌ Top bar: "Good morning, Ramesh" · 02 Dec 2026 · [Property ▾] [Month ▾] [🔔] [avatar] ┐
│ Row 1 KPIs: [HERO blue: Collected this month ₹2,75,550 ↑3.2%] [Pending ₹48,000]     │
│             [Overdue ₹21,500 (danger)] [Occupancy ProgressRing 86%]                   │
│ Row 2: [BarChart card "Collection by month" + SegmentedControl Month·Quarter·Year]    │
│        [Top overdue flats: ListRowCards with flat, name, amount, days, Remind arrow]  │
│ Row 3: [PromoBanner "6 flats overdue — send reminders →"]                            │
│ Row 4: [Open complaints by priority] [Leases ending in 30 days] [Expenses this month] │
└──────────────────────────────────────────────────────────────────────────────────────┘
```
Data from `mv_monthly_summary`, `v_defaulters` (Supabase Data API).

Layout as built: Property / Month filters (labels always floating, 10 px top room) · KPI cards in `KpiGrid` · "Collected by month" chart (280 px high) 2/3 + "Top overdue flats" 1/3, stacked below 1024 px · leases ending soon.

### Properties
- Grid of `TileCard`s: 2026-12-21: photo across the top (180 px; soft blue with a building icon and "Add photo" when there is none), name, city caption, "40 flats · 34 occupied"; white round Edit button. Property page: the photo as a banner (260 px, phone 190 px).

### Flats grid
- `TileCard` per flat: number (h2), type caption, occupant name, due amount (`MoneyText`), `StatusChip`. Card is blue when selected; a small coloured dot shows dues (green paid, amber due, red overdue, grey vacant).
- Toggle grid/table with a `SegmentedControl`. `TextTabs` for blocks (Block A · Block B · All).

### Flat detail
- Header card: flat number, property, occupant `AvatarCard` (compact), balance hero chip, actions (Record payment = PrimaryButton, Send link = SecondaryButton).
- `TextTabs` for sections; each section in its own white card.
- Tenant without a lease: orange chip "Lease missing" instead of Vacant (also on the building tile and in the flat list) and a primary **Add lease** button.

### Record payment (dialog)
- White radius-24 dialog. Balance shown in a `primarySoft` panel. Mode = `SegmentedControl` (Cash · UPI · Cheque · Bank); reference; date (today).
- Primary: "Save & send receipt". New balance shown live; amount > balance is kept as advance rent (blocked only for a bill without a tenant).

### Invoice detail
- Header card: invoice no., `StatusChip`, due date, total / paid / balance as three small KPI blocks.
- Lines table; payments list; actions: Record payment · Send payment link · Download PDF · Cancel (reason required, `danger`).
- More than the balance shows a green box "₹X kept as advance rent" (P1-PAY-11), never an error, when the bill has a tenant.
- Home: "To do today" card (P1-RPT-06) under the rent card; one line per kind of work, only when there is some; "All done for today" when empty.
- Caretaker app (P1-CTK-01): four bottom tabs, large rows, one amount or number per page; the save button says what happens ("I took ₹500 in cash"). Never a delete button.
- Room photos (P1-OCC-12): one card per place, blue "When they came" left, amber "When they left" right; the photo shows at once and is sent behind it.

### Settings
- `ListRowCard` list (Organization, Billing rules, Reminders, Subscription, Audit log) with RoundArrowButtons; inside each, `FormSection` cards; on/off settings as `Toggle` rows (like the Permission list in the reference).

### Login
- Title "Welcome back", three cards: Owner / admin, Resident and Operator (opens the operator website; not in the phone app), then: owner = email + password with Log in, then two outlined buttons (Continue with Google, Sign in with mobile number → number → 6-digit code); resident = full name + mobile number. No other links or legal line (ADR-046).
- Split screen ≥ 1024 px: left = blue gradient panel with product name and one line ("Rent, dues and repairs in one place"); right = white card with the form. < 1024 px: form card only.

### Resident Home (P2) and visitor approval (P3)
- Resident Home: hero blue card "₹12,500 due by 05 Dec" + white "Pay now" button; if nothing due, white card "All paid ✓" + last receipt. Below: notices and complaints as `ListRowCard`s.
- Visitor approval: full-screen white card, visitor photo in a ring, name, purpose; **Allow** (success) / **Deny** (danger) buttons, 60 s countdown ring.

### Green design (P1-UX-03, ADR-056)

This replaces the colours in sections 1 and 2; the values are in `app/src/ui/theme.ts`.

- One strong green card per page (`heroBg`); gold only for the first thing to do or the progress line.
- Home on phones: main card, four round buttons (`RoundButtons`), to-do list, picture cards, chart.
- Main buttons of a page go in the frame's `actions`; phones show them above the tabs.
- `?add=1` opens a page's form at once (`useAddNow`); the + uses it.
- Blue (`info`) = on its way, green = done, amber = waiting, red = late.

### Forms (P1-UX-02)
All from `app/src/ui/form.tsx`; never draw a box yourself. Label above the box (never inside or on the border), box at least 54 px with 16 px text (smaller makes phones zoom). The icon comes from the field's name (`iconOf`); pass `icon` when it does not fit. Up to four short answers: `Choices`; more: `SelectField` (a sheet on phones). Help and mistakes go under the box.

### Pictures (P1-UX-01)
One style, from `app/src/ui/art.tsx`. Use one where a person decides (login, Add tenant), where a page is empty, and at a good moment (payment received). At most one on a main card. Never behind amounts, lists or forms; the words must work without it.

## 8. Accessibility & devices

| Rule | Target |
|---|---|
| Touch targets | ≥ 48 px (guard app ≥ 56) |
| Text size | Body 14 px web / 16 sp mobile; supports 130% scaling without clipping card content |
| Contrast | Body text `text` on white; never `textMuted` for amounts or status; white on `primary` only at ≥ 14 px / 500 |
| Colour | Status always has a label; selected blue tiles also show a check or bold title for colour-blind users |
| Screen readers | Every icon button has a semantic label; charts have a text summary ("Highest: Feb, ₹3,50,000") |
| Keyboard (web) | Full tab order, visible blue focus ring (2 px), Enter submits, Esc closes dialogs |
| Breakpoints (web) | Shell: ≥ 1024 sidebar (260 px) · < 1024 drawer from top-bar menu button · > 1920 main column max 1600 px, left-aligned. KPI grid (`KpiGrid`, by window width): ≥ 1400 → 4 per row · 1024–1399 → 3 · 600–1023 → 2 · < 600 → 1; equal width and height per row. Dashboard row 2: chart 2/3 + top overdue 1/3 at ≥ 1024, stacked below. Checked at 1280×720, 1440×900, 1920×1080, 768×1024 (`ui_kit/test/app_shell_layout_test.dart`) |
| Motion | Card hover lift 2 px + shadow; 150–200 ms ease-out; respects reduce-motion |
| Phones (resident/guard web apps) | Chrome on Android 8.0+ and Safari on iOS 16.4+; tested on a low-end 2 GB Android phone (shadows reduced if frame rate drops) |
| Phone layout (MOB-03) | `isPhone` = narrower than 700 px or lower than 500 px. `AppShell(phone: PhoneNav)` gives the title bar and bottom tabs; `TableCard` rows become cards; forms use `AppDialog` (full screen, open with `useSafeArea: false`); status chips go under the text (`StatusTile`). Owner helpers in `admin_web/screens/common.dart`: `filterBox` / `halfBox`, `fieldRow`, `phoneActions`, `ExtrasTile`, `openPage` (push on phones, so back returns to the list). Both sides done; the owner side is in English only |

## 9. Copy & localisation

- All strings in ARB files (`en`, `hi`, `mr`); no hard-coded text.
- Short card labels (≤ 3 words) like the reference; detail goes in captions.
- Error messages say what happened + what to do: "Payment is more than the balance (₹2,000). Enter ₹2,000 or less."
- SMS templates ≤ 160 characters; WhatsApp templates Meta-approved.

## 10. Implementation notes (Flutter)

- One `ThemeData` built in `ui_kit/theme.dart` from the tokens above (`ColorScheme` seeded manually, not `fromSeed`, so the exact blues are kept); `ThemeExtension<AppTokens>` for radius, shadows, soft colours.
- Fonts bundled as assets (Poppins 400/500/600, Noto Sans Devanagari 400/600). Adding them as assets needs no new package.
- Shadows via `BoxShadow` from tokens; gradients only on hero cards, active tiles and the promo banner.
- Icons: Flutter's built-in `Icons.*_outlined` / `Icons.*_rounded` set (no package). Thinner variable-weight Material Symbols would need an extra package, so that needs an ADR first.
- Charts: `fl_chart` styled per `BarChart` above (already in the stack).

---

## Screen status

> 2026-12-20 (ADR-048): every screen below also exists in `app/src/{owner,tenant,ops}` (React Native Web) with the same layout and texts; those are the live ones.

> Update when a screen moves stage. Stages: ⬜ not started · ✏️ designed · ⏳ building · ✅ shipped.

| App | Screen | PRD IDs | Stage |
|---|---|---|---|
| Admin | Login (Google or mobile number, ADR-046) / Reset (not linked) | P1-AUTH-01..03 | ⏳ |
| Admin | Onboarding | P1-AUTH-04 | ⏳ org name, your name, mobile only; invoice details moved to Settings → Billing rules (2026-12-06); first-property step pending; "Signed in as … · Use another account" (2026-12-08) |
| Admin | Dashboard | P1-RPT-01..02 | ⏳ built, full-window responsive layout (2026-12-06), needs live data check. Phones (2026-12-24, `home_phone.tsx`): navy Rent received card → late row → 2×2 Empty rooms / Complaints / Money spent / Left with you → Leases ending soon, Last 6 months; pages `/late`, `/leases-ending`, `/collection` |
| Admin | Properties + form | P1-PROP-01..03 | ⏳ 2026-12-07: property page = building view per block; ⋮ on a block (Rename / Delete with its flats, refused while a flat has a tenant) and on each flat (Edit / Delete, occupied flats say "End the lease first"); flats outside any block: ⋮ → Delete all flats (2026-12-08) |
| Admin | Flats grid + form + import | P1-PROP-04..07, 09 | ⏳ (no table view yet); 2026-12-27 phones (`flats_phone.tsx`, `ui/steps.tsx`): count boxes, one line per flat, flat page as rows, Add flats and Add tenant one question per page; 2026-12-20 Add flats: floors (− 3 +) · flats on each floor (− 2 +) · type chips · ground floor · numbering (2026-12-24: No letter / One letter / A letter for each type, then 101 or 1, 2, 3 and Start from), with the building drawn below; tap a flat = type, number, remove, on every floor or only there. Building view: dashed Add a floor on top, dashed + on each floor. Add flats on a property with flats asks: floor / one flat / wing / Excel |
| Admin | Flat detail | P1-PROP-08 | ⏳ built (6 tabs) |
| Admin | Occupants + lease + move-out | P1-OCC-01..08 | ⏳ built; 2026-12-08: Occupants = full-width list (name + mobile, flat, rent + payment day, chips, call, filter "KYC to review"); Payments: "To approve (N)" UPI screenshots (View / Approve / Reject with reason), also on the flat Payments tab; Settings → Billing: UPI QR image; tenant page: KYC banner + Approve KYC / Reject KYC with reason (ADR-036); a row opens the tenant page `/occupants/:id` (Back, Call, Open flat, full profile); 2026-12-07: Add occupant with rent terms + first-bill preview (one transaction); cards show this month's status and deposit; flat page: this month, deposit, monthly record per year, one "Add charge" dialog (one-time / monthly); lease form "Rent & payment" (rent, payment day, grace, maintenance/water) and "Rent ₹X due on the Nth" on flat detail + Occupants (2026-12-06) |
| Admin | Charges + billing settings | P1-BILL-01..02 | ⏳ built |
| Admin | Invoices list + detail | P1-BILL-03..11 | ⏳ built |
| Admin | Record payment + payments list | P1-PAY-01..08 | ⏳ built |
| Admin | Expenses | P1-EXP-01..04 | ⏳ built |
| Admin | Complaints | P1-CMP-01..04 | ⏳ built |
| Admin | Notices + messages log | P1-NOT-01..06 | ⏳ built |
| Admin | Reports (Overview with charts first) | P1-RPT-03..05 | ⏳ built |
| Admin | Settings + subscription + audit | P1-SET-01..04 | ⏳ built (upgrade via operator) |
| Admin | Settings → Old register | P1-OCC-09 | ✅ 2026-12-22: photo / gallery / Excel buttons, one card per row (flat, name, mobile, rent, deposit, start, family), red border + reason, Add all, Add a row |
| Admin | Language | P1-I18N-01, P1-NOT-07 | ✅ 2026-12-27: chips English · हिन्दी · मराठी on login, More (top) and Settings → Organization, which also has the language of messages; per tenant in Add / Edit tenant; translate buttons in New notice |
| Admin | Add tenant: Family or Bachelors | P1-OCC-10 | ✅ 2026-12-27: two large choices; bachelors = list of people (each opens a page with papers), then who pays; flat page shows the family photo, "Bachelors · 4" and "Pays the rent" |
| Admin | Family members | P1-OCC-11 | ✅ 2026-12-28: own step in Add tenant after the main person; each member opens a page with relation and papers; list with Add family member on the flat's page |
| Admin + Resident | 🎤 Speak and voice notes: complaint form, notice form, expense note; play on complaint page and notices | P1-VOICE-01 | ✅ 2026-12-22: Speak / Stop 0:12 / Writing… button, Record a voice note, player with Remove |
| Operator / Owner invites | ops: Owner invites (list with Pending / Joined / Revoked, Invite an owner dialog: name, email, mobile, plan, valid till; Copy message, Resend email, Revoke with reason). Admin set-up page: open to every login (ADR-047); name pre-filled from an invite and "Choose a password" for invite-email logins | P1-OPS-09 | ✅ built 2026-12-09 |
| Police verification | resident: More → Police verification (main tenant): intro, 4-step form, status card, edit & resubmit, Download certificate. Admin: Police verification page (flat, tenant, phone, status, Download + New badge, details dialog) and status line on the tenant page. Ops: list with status filter + badge, detail page with photo / ID scan, Approve & upload certificate, Reject with reason | P2-RNT-10, P1-ADM-12, P1-OPS-10 | ✅ built 2026-12-09 |
| Rent agreement | admin: Rent agreement page (flat, tenant, phone, status, sent on, Download + New badge, details dialog with Edit / Cancel / Download), Apply page (flat, then only the missing steps: owner details, property documents, terms), Owner details page, status line on the tenant page. Resident: More → Rent agreement (main tenant, badge when it is their turn): status card, terms, one-page form, Download. Ops: list with status filter + badge, detail page with all documents, Mark in process, Register & upload, Reject with reason + who fixes it | P2-RNT-11, P1-ADM-13, P1-OPS-11 | ✅ built 2026-12-12 |
| Operator | `apps/ops_web` (ADR-041): Login (email + password, no authenticator) → Dashboard (KPIs, new organizations per month, plans ending in 7 days, failed jobs) · Organizations (search, plan/status filters) → detail (contacts, plan + valid till, usage vs limits, suspend/reactivate with reason, who · what · when) · Users & support (search by mobile / name / email; disable / enable / remove resident, reason required) · Announcements (all or one plan, start/end, live/scheduled/ended) · Plans · Failed jobs. Admin site: announcement banner above every page (close = dismissed); old `/ops` page removed | P1-OPS-01..08 | ✅ built 2026-12-09 |
| Admin | Login → Resident option (ADR-050): Login ID (mobile) · Password · "Sign in as resident" → opens the resident app signed in; no Google | P2-RES-02 | ⏳ built (2026-12-20) |
| Resident | Sign in (ADR-050): Login ID (mobile, +91) · Password · Sign in. Family: name, relation, mobile → sign-in details dialog (Copy / WhatsApp) | P2-RES-02, 04 | ⏳ built (2026-12-20) |
| Admin | Resident app → Invites: Invite tenant → dialog with website, login ID, password (Copy details / WhatsApp); list status Not signed in yet / Joined / Locked / Revoked; New password, Revoke. Tenant page: Share login | P2-RES-01, 05 | ⏳ built (2026-12-20) |
| Admin | Bills: three counts that pick the list (Not paid / Late / Paid), search, rows (name, flat, what for, late or pay by, amount left, Take money, call, WhatsApp), Add other bill as main button, make rent bills now and cancelled bills below | P1-UX-07 | ⏳ built (2027-01-01) |
| Admin | Light bills: month card (progress), three counts that pick the list (To read / Done / Not paid), search, meters (Read → new reading; Take money, call, WhatsApp), empty flats, main meter with a usage bar, price and stickers; Take meter photo is the main button (phones: above the tabs); New reading dialog (flat, photo, last number, large number, amount, More options, Old readings); Saved (WhatsApp, Next meter) | P3-OPR-06, P1-UX-06 | ⏳ built (2027-01-01) |
| Admin + Resident | Branding: Settings → Organization → Branding card (owner only: brand name, logo preview, Upload logo / Remove); `AppShell` shows the logo (38 px, falls back to the app's own logo) and the brand name (2 lines max) | P1-SET-05 | ⏳ built (2026-12-08) |
| Admin | Super Admin | P1-OPS-01..04 | ⏳ built |
| Resident | Layout from `frontend/Resident - UI` (RW* web artboards, 2026-12-06): shared AppShell sidebar (Menu · My account · "Your owner" card) + top bar (search, flat switcher, bell, avatar); Dashboard (greeting, Pay / Raise complaint, 4 KPIs, rent paid 12 months, unpaid bills, notices, complaints, lease card); Bills table + bill panel; Payments & deposit (new `/payments`); Complaints list + status steps + chat; Notices card grid; My lease (period, terms, people, moving out). Profile / Documents / Family keep their content in the new frame. Login (Google / email code / mobile + SMS code, ADR-031) / Dashboard (dues, rent paid, deposit, 12-month chart) / Bills / Pay / Receipts — left navigation | P2-RES, P2-RBL | ⏳ built; 2026-12-08 (2): 2026-12-08 (4): bills show the full rent "Rent Dec 2026" (no day ranges, ADR-040); 2026-12-08 (3): login page banner "Your access to the flat has ended…" after move-out sign-out (ADR-039); Pay by UPI page (amount, UPI ID + copy, QR, Open UPI app, screenshot + UTR + amount, Send to owner), Pay now on dashboard rows incl. deposit, "Paid ₹X · waiting for owner" / "Not accepted: reason" on bills; 2026-12-08: KYC stage card on Home + Profile (Complete your KYC / under review / rejected + Fix now / verified chip), warning before changing an approved KYC; Home hero: due by / overdue since (danger) / All paid ✓ + last receipt + next rent, "Rent ₹X · due on the Nth", Pay now for all dues; Pay now on each unpaid bill; receipt dialog; UPI fallback (2026-12-06); 2026-12-07: "To pay" list (lines, one-time charges, deposit, own Pay now, Pay all), totals Paid this year / Pending / Overdue / Deposit, monthly record per year, live reload, "Online payment isn't set up"; 2026-12-07 (2): rebuilt against `frontend/updated resident ui` — design KPI tiles, chart + Unpaid bills, menu badges, owner card, Pay page `/pay`, Receipt page `/payments/:id`, notices "N hours ago" + author, lease extras |
| Admin | Settings → Billing rules → Online payments (Razorpay) card: status, webhook URL, Connect / Change keys | ADR-030 | ⏳ built (2026-12-06) |
| Resident | Complaints + chat | P2-RCM | ⏳ built |
| Resident | Notices / Notifications / Documents / Lease / Family / Language | P2-RNT, P2-RES-04 | ⏳ built |
| Admin | Resident app page (invites, lease requests, document review) | P2-ADM-01..03 | ⏳ built |
| Resident | My profile & KYC (details, Aadhaar, PAN, photo, signature) | P2-RNT-04 | ⏳ built |
| Admin | Occupant KYC chip + tenant profile with documents folder (Occupants page, flat page); full Add/Edit occupant form with uploads + Aadhaar auto-fill | P1-OCC-01, P2-ADM-03 | ⏳ built |
| Guard | All screens | P3-GRD | ⬜ |
| Resident | Visitor approval / Passes / Parcels / SOS | P3-RGT | ⬜ |
