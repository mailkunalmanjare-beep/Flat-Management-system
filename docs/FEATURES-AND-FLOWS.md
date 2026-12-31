# roomsOne / FlatDesk: all features and flows

Written on 20 December 2026 from the code itself (screens, server, database), not from the plan.
Everything in sections 1–14 exists in the code. What does not exist is listed in section 15.

**Names:** the Android app is called **roomsOne**. The websites still show the name **FlatDesk**.

## Contents

1. [The apps and who uses them](#1-the-apps-and-who-uses-them)
2. [Sign-in and accounts](#2-sign-in-and-accounts)
3. [Owner features, page by page](#3-owner-features-page-by-page)
4. [Tenant features, page by page](#4-tenant-features-page-by-page)
5. [Operator features, page by page](#5-operator-features-page-by-page)
6. [Flows, step by step](#6-flows-step-by-step)
7. [Billing and money rules](#7-billing-and-money-rules)
8. [Messages and notifications](#8-messages-and-notifications)
9. [Jobs that run by themselves](#9-jobs-that-run-by-themselves)
10. [Plans and limits](#10-plans-and-limits)
11. [All statuses and choices](#11-all-statuses-and-choices)
12. [Files, PDFs and Excel](#12-files-pdfs-and-excel)
13. [Safety and privacy](#13-safety-and-privacy)
14. [Technical overview](#14-technical-overview)
15. [Not built yet](#15-not-built-yet)

---

## 1. The apps and who uses them

| App | Who | What it is for |
|---|---|---|
| Owner website | Flat owner | Runs everything: buildings, tenants, bills, payments, repairs, reports |
| Tenant website (can be installed on a phone) | Tenant and family members | Sees bills, pays, raises complaints, reads notices, gives documents |
| Operator website | You, the platform operator | Manages owners, plans, police verification, rent agreements, support |
| Android app roomsOne | Owner **and** tenant | One app. After sign-in the role decides which side opens |

How the Android app behaves:

- One login page with two choices: Owner and Resident. The app remembers the choice after a restart.
- An operator account sees "Please use the operator website".
- A tenant who moved out returns to the login page and reads why.
- Bottom tabs for the owner: Home, Flats, Bills, Complaints, More. For the tenant: Home, Bills, Complaints, Notices, More.
- On phones, wide tables become cards and forms open as full pages.
- Call, WhatsApp and UPI links open those apps.

## 2. Sign-in and accounts

### Owner

- Sign in with **Google**, or with a **mobile number and a 6-digit SMS code**. The code can be sent again.
- Anyone can join. No invitation is needed.
- First sign-in opens a short set-up page: business or owner name, full name, mobile number. Everything else starts with defaults.
- **Two-step verification** (optional): a 6-digit code from an authenticator app. Turn it on or off on the Security page.
- Email and password login, forgot password and reset password pages still exist, but the main login page does not link to them.

### Tenant and family

- Sign in with a **login ID (the mobile number) and a password**. The password is made when the owner adds the tenant.
- A lost password cannot be looked up: the owner makes a new one. No Google or SMS code.
- Every 5th wrong try locks that number for 15 minutes.
- One mobile number belongs to one person. A number already used by someone else is refused when the owner types it.
- One tenant can have more than one flat of the same owner, and switches between them.
- Someone without an invite sees "Ask your owner to invite you".

### Operator

- A password only (no email), on a separate website. Any other account sees "This site is for platform operators".

### Signing out and closing accounts

- Everyone can sign out.
- A tenant can **delete the account**: access ends at once, personal details are removed after 30 days.

## 3. Owner features, page by page

### Every page

- Menu with number badges: overdue bills, open complaints, payments to approve, new police certificates, rent agreements to act on.
- Search box: flat, tenant or invoice.
- Property filter in the top bar (website).
- Operator announcements as a banner the owner can close.
- Help window and sign out.
- The owner's own name and logo in the menu and the browser tab.

### Dashboard (Home)

- Filter by property and by month (last 12 months).
- Eight tiles: collected this month (with the billed amount), pending, overdue (with number of flats), occupancy, expenses, net income, open complaints, leases ending in 30 days.
- Chart of money collected per month.
- **To do today**: payments to check, people to remind, open complaints, light meters to read, leases ending. Tap a line to do it. A person you call or message leaves the list until tomorrow.
- Top 5 overdue flats, with Call and WhatsApp buttons and a ready message.
- Leases ending in the next 60 days, coloured at 30 and 7 days, with Call and WhatsApp.
- A hint to add the first property when there are no flats.
- On a phone the page is simpler: rent received and still to come, **To do today**, empty rooms, complaints, money spent, money left, leases ending soon and the last 6 months.

### Properties

- Add, edit and archive a property: name, address, city, state, pincode, photo (PNG or JPG; a big picture on the card and on the property page). Its flats must be archived first.
- Each block is drawn **like the real building**, floor by floor, with colours and text for vacant, occupied, maintenance, paid, due and overdue.
- Filter by status, dues and flat type. Flats that do not match fade.
- Blocks or wings: add, rename, delete. Deleting a block deletes its flats too, but is refused while a flat has a tenant.
- **A whole building at once** with a few questions: floors, flats on each floor, type, what is on the ground floor, how flats are numbered (101, 102… or 1, 2, 3…). The building is drawn while answering; tap a flat to change its type or number, on every floor or only there. Up to 300 flats at a time.
- **Add a floor** on top of a building: same flats as the floor below, numbers continue. **+** on a floor adds one flat there with the next number filled in. The top floor can be deleted while it has no tenants.
- **Import flats from Excel**: download the template, fill it, upload it. Up to 1,000 rows at a time. Bad rows are skipped and listed with the reason. Missing blocks are created.
- Delete all flats outside any block.

### Flats

- One list of every flat in every property, with search and tabs.
- **On phones:** four boxes with counts (All, Full, Empty, To pay) and one line per flat: number, tenant and what is unpaid. An empty flat has **Add tenant** on its line; a tenant without rent has **Add rent**.
- Add, edit, archive or delete a flat: number, floor, block, type, area in sq ft, status.
- The same flat number cannot be used twice in one block.
- "Occupied" is set by the lease, never by hand.
- A flat with a tenant but no lease shows **Lease missing** and an Add lease button.

### Flat page

On phones the page starts with who lives there (Call, WhatsApp) and what is unpaid (Record payment); the parts below are rows that open one by one.

| Tab | What is there |
|---|---|
| Overview | Flat details, current people, dues, month-by-month payment record, past occupants, reminder settings for this flat, waiting payment screenshots |
| Lease | Rent, payment day, grace days, dates, deposit; add or edit lease, record deposit, deductions, move out, settlement PDF |
| Charges | Monthly or one-time charges |
| Invoices | Bills of this flat; create a one-off bill |
| Payments | Payments of this flat; receipt PDF, reverse a wrong one |
| Complaints | Complaints of this flat |

### Occupants

- List with search by name, mobile, flat or property, and status filters, including "KYC to review".
- Each row shows mobile, flat, rent and payment day, KYC state, deposit due and a Call button.
- **Add tenant**: on phones in short steps (which flat, who, how much rent, check); on computers one form. It saves person, lease and deposit together, and can send the invite at once. It shows the first bill's amount and date before saving.
- Types of occupant: tenant, family, or the owner living there.
- Someone added by mistake, without a lease, can be deleted. Others are moved out.

### Tenant page (profile and KYC)

- Personal details, emergency contact, occupation, people living there, ID type with last 4 characters.
- Documents folder: add, open, download, remove.
- **Approve or reject the KYC** with one decision. Rejecting needs a reason the tenant will see.
- Upload an Aadhaar photo: its QR code fills in name, date of birth, gender and address.
- Latest police verification and rent agreement status.

### Invoices

- List by status. Open one to see lines, totals and payments.
- **Generate now** for a month, instead of waiting for the night job. Flats already billed are skipped.
- One-off ("ad hoc") invoice with several lines: description, quantity, rate.
- Record a payment, send a Razorpay payment link by SMS or WhatsApp (or copy it), download the PDF, cancel with a reason.

### Light bills

- **Print stickers**: an A4 sheet per building; each flat's sticker has a QR code and a number. Paste it beside the meter.
- **Take meter photo**: the flat and the reading fill in. The owner checks them with the photo, or types them.
- Shows last reading, this reading, units, price per unit and amount. Saving makes the tenant's bill and offers a WhatsApp message and the next meter.
- The first reading of a flat only starts the count. A changed meter starts again. A vacant flat gets a reading without a bill.
- **Starting reading**: Add tenant and New lease have an optional "Light meter" box (reading + date, e.g. from last month's light bill). It is saved without a bill; the first light bill counts from it. A number lower than the flat's last reading is refused.
- **Main meter** (Settings → Billing rules, on/off per property): when the owner's main meter also counts the tenants' sub-meters, Light bills shows a Main meter card. Add its reading (typed; "The meter was changed" starts again). It shows main meter units, the tenants' units read in the same days, and "You used" = the difference. Only the newest reading can be deleted. Tenants never see it.
- Top of the page: meters read this month, units used, bills made and money not paid. A new owner sees 3 starting steps.
- Lists: To read, Read, Not paid (with a WhatsApp reminder) and Empty flats, with search. Each flat's history has photos and bars of units used.
- Warns when a reading is more than double the usual use. After saving, it goes on to the next flat.
- The newest reading can be deleted; its unpaid bill is cancelled.
- Price per unit is saved once and can be changed for one reading.

### Payments

- All payments, and a **To approve** tab with tenants' UPI screenshots.
- Record a payment: amount, mode (cash, UPI, cheque, bank), reference, date, note. Part payments are allowed.
- Receipt PDF for every payment. After saving, a popup sends the receipt text on WhatsApp.
- **Advance rent**: a tenant can give several months together (type more than the bill, or Take advance rent on the flat page). One receipt; it pays the open bills, then the next bills by itself. The rest is shown to both and returned at move-out.
- Reverse a wrongly typed payment with a reason. Nothing is deleted.

### Expenses

- Add, edit, remove: property, category, amount, date, vendor, note, bill photo or PDF.
- One month at a time, with category and property filter and the total.

### Complaints

- Log a complaint for a flat or a common area: category, priority, title, description, preferred visit time, up to 5 photos.
- List with status filter and age in days.
- Change the status, chat with the tenant (new lines appear by themselves), or write an **internal note** the tenant never sees.

### Notices

- Write a notice for all flats, one property or chosen flats.
- It always appears in the tenant app. SMS and WhatsApp can be added.
- Remove a notice from the tenants' feed.
- **Message log**: every SMS and WhatsApp with recipient, status, time and error.

### Resident app (invites and requests)

- **Invites**: see who has not signed in, joined, is locked or revoked. Share the login ID and password by WhatsApp or copy, make a new password, remove access.
- **Lease requests**: renewal or notice to vacate. Approve or reject with a note. The lease itself is then changed on the flat page.
- **KYC to review**: tenants waiting for a decision.

### Police verification

- Follows each tenant's application: flat, tenant, status, all details (read only).
- Download the certificate when it is ready. New ones show a badge.
- The owner does not approve or reject. The operator does.

### Rent agreement

- Apply for a flat with an active tenant. Terms are filled in from the lease.
- Owner details and witness 1 are saved once and reused. Ownership proof and electricity bill are saved once per property.
- Terms: start and end date, months, rent, deposit, purpose, lock-in months, notice months, maintenance (included, paid by tenant, or none).
- Use another witness for one agreement.
- Edit or cancel while waiting for the tenant. Fix and send again if it comes back.
- Download the registered agreement.

### Reports

The page opens on **Overview**: charts of the last 1, 3, 6 or 12 months (received and spent, who has to pay, spent on what, how they paid, full and empty flats). Every report also has a chart above its entries.

Five reports, for a date range of up to 5 years and all or one property. Each can be saved as **Excel** or **PDF**.

| Report | Shows |
|---|---|
| Collection | Date, receipt, flat, paid by, mode, amount |
| Dues & defaulters | Flat, occupant, phone, invoice, due date, days late, balance |
| Expenses by category | Category, entries, amount |
| Income vs expense | Month, collected, expenses, net |
| Flat ledger | Every bill and payment of one flat with a running balance |

### Settings

- **Old register** (P1-OCC-09): Settings → Old register. Take a photo of each register page, or upload an Excel file. The AI (OpenAI) reads tenants, mobiles, family members, rent, deposit and start date, and finds the flat. Every row is shown to check and correct; rows with a problem are marked red. **Add all** adds each tenant (with a lease when rent is filled in) and their family. A row that fails stays on the screen with the reason. The photo is not saved.
- **Voice** (P1-VOICE-01): a 🎤 **Speak** button under the complaint description (tenant), the notice message and the expense note (owner): tap, speak in Hindi, Marathi or English, tap again; the words are added to the box to check. **Record** adds a voice note (up to 2 minutes) to a complaint, or sends a notice as a voice message, with or without text. The owner plays a complaint's voice note on the complaint page; tenants play a voice notice when they open it. Recording works in the websites (Chrome, Safari); the Android app waits.
- **Languages** (P1-I18N-01, P1-NOT-07): the owner app is in English, Hindi and Marathi (login page, More, Settings). Messages to tenants have their own language: one for all in Settings, or another for one tenant in Add / Edit tenant. New notice can translate the text; the owner reads it before publishing.
- **Family or Bachelors** (P1-OCC-10): Add tenant first asks who will live there. Family: one tenant and a family photo. Bachelors: every person with mobile, Aadhaar, PAN and photo, and one of them pays: the bill, reminders and login go to that person.
- **Family members** (P1-OCC-11): after the main person, each member with their relation, an optional mobile number and their papers; also later on the flat's page.
- **Room photos** (P1-OCC-12): on the flat's page and in Move out; each place of the room with a photo from when the tenant came and one from when they left. The tenant sees the same photos under Lease.
- **Caretaker** (P1-CTK-01): More → Caretakers. Add a name and mobile number, share the login. They take cash, read meters and see complaints in their own small app; payments say "Taken by" and their name.

| Tab | What can be changed |
|---|---|
| Organization | Business name; brand name and logo (PNG or JPG, up to 2 MB) that replace FlatDesk for the tenants and on PDFs |
| Billing rules | Due day, days before due to make the bill, grace days, late fee, part payments on or off, reminders on or off and their days, invoice and receipt prefix, UPI ID, bank details, UPI QR picture, own Razorpay account |
| Subscription | Current plan, valid till, flats used, messages used, all plans. To change the plan the owner contacts support |
| Audit log | The last 100 changes: when, what record, what changed from and to |

### Security

- Turn two-step verification on or off.

## 4. Tenant features, page by page

All tenant pages are in **English, Hindi and Marathi**. The language is chosen under More.

### Home

- KYC banner: complete it, under review, rejected with the reason, or verified.
- Total due with overdue and due-by text; "All paid" and the next rent date when nothing is due.
- Monthly rent plus maintenance, security deposit, amount paid this year.
- Chart of rent paid in the last 12 months: on time, part or late, unpaid.
- Unpaid bills with Pay now, Pay all, and pay the deposit.
- Latest notices, open complaints and the lease.
- Month-by-month payment record for a chosen year.

### Bills

- Tabs: all, unpaid, overdue, paid.
- One bill: lines, total, paid, balance, grace date, latest payment, PDF, Pay now.
- When a screenshot was sent: "Paid ₹X · waiting for owner", or the owner's reason if not accepted.

### Pay

- With the owner's Razorpay (website): everything due, one bill, or another amount; by UPI, card or net banking.
- Without Razorpay, and always in the Android app: pay the owner's UPI ID or QR, then send a screenshot.

### Payments and deposit

- All receipts with PDF, deposit paid and returned, total of this year.
- **Download all receipts** as one ZIP file.
- Receipt page: amount, date, method, reference, bill balance before and now, what is still due.

### Complaints

- Raise one: category, title, description, up to 5 photos, preferred visit time.
- Follow it on a progress bar and chat live with the owner.
- When it is resolved: rate it 1 to 5 with feedback, or say it is not fixed and reopen it.

### Notices and notifications

- Notices with All and Unread tabs. Opening one marks it read.
- Notification list with a live number on the bell. A tap opens the right page. Mark all read.

### More

| Page | What is there |
|---|---|
| My flats | Switch between flats |
| Your owner | Name, business, phone |
| My profile & KYC | Details, emergency contact, police station; Aadhaar, PAN, photo and signature; optional passport and police paper; fill from the Aadhaar QR code |
| My lease | Period, terms, people, requests; ask for renewal or give notice to vacate; signed agreement |
| Family members | The main tenant adds or removes people, who sign in with their own name and number |
| Documents | Agreement and other files; upload own documents |
| Police verification | Main tenant only: apply, follow, fix, download the certificate |
| Rent agreement | Main tenant only: see terms, add details, download the agreement |
| Language, sign out, delete account | Choose English, Hindi or Marathi; leave the app; close the account |

Changing an approved KYC first shows a warning, because the owner must approve it again.

## 5. Operator features, page by page

| Page | What it does |
|---|---|
| Dashboard | Organizations (active, suspended, per plan), flats, active tenants, tenant logins, new organizations per month, plans ending in 7 days, money recorded this month, failed jobs |
| Organizations | Search by name, owner's email or phone; filter by plan and status |
| Organization page | Owner and staff contacts, plan, usage against limits, last activity, latest actions (who, what, when); change plan and end date; suspend or reactivate with a reason |
| Owner invites | Invite an owner by email or mobile with a plan and end date; copy the message, send the email again, revoke |
| Rent agreements | Both parties' details and documents; mark in process, upload the registered agreement, or reject and say who must fix it |
| Police verification | Full application with photo and ID scan; approve with the certificate, or reject with a reason |
| Users & support | Find any account by mobile, or owners and staff by name or email; disable or enable a login; remove a tenant's account so the number is free again |
| Announcements | Banner for all owners or owners on one plan, with start and end; add, edit, delete |
| Plans | Name, price per flat, flat limit, messages per month, features |
| Failed jobs | Background jobs that failed 5 times; retry them |

In the organization and support pages the operator sees only counts and owner contacts. Tenants' names, documents and bills are hidden. The exceptions are police verification and rent agreements, which the operator must process.

## 6. Flows, step by step

### 6.1 A new owner starts

1. Opens the owner website or the app and chooses Google, mobile number, or email and password (a login made in Supabase).
2. Fills in business name, full name and mobile.
3. The organization starts with a **14-day Pro trial**, then moves to Free. An operator invite starts it on the invited plan instead.
4. Adds the first property, then its flats (one by one, whole building, or Excel).
5. Sets billing rules, UPI ID and QR, and if wanted the Razorpay account.

### 6.2 Adding a tenant

1. Owner opens Add tenant and picks a vacant flat (or presses Add tenant on the empty flat).
2. Types name, mobile, rent, start date, payment day, grace days, deposit, and if wanted monthly maintenance and water.
3. The server checks that the mobile number is free.
4. Person, lease and deposit are saved together. The flat becomes Occupied.
5. The first bill is made at once if its time has come.
6. The invite is saved. The tenant gets an SMS if messages are left in the plan, and the owner shares the login ID and password by WhatsApp. The SMS does not have the password.

### 6.3 Tenant signs in the first time

1. Opens the tenant website or the app and types name and mobile.
2. The account is created and linked to the flat.
3. Home asks to complete the KYC.

### 6.4 KYC

1. Tenant fills in the details and uploads Aadhaar, PAN, photo and signature.
2. When all are there, the state becomes **Submitted** and the owner sees it under KYC to review.
3. Owner approves: details and documents are verified. Or rejects with a reason.
4. The tenant is told. After a rejection they fix it, and it goes back to the owner.

### 6.5 Monthly billing

1. Every night at 00:30 the system looks at every active lease (plans Basic and higher).
2. It makes the bill some days before the payment day (default 5).
3. The bill has the rent plus the flat's monthly charges, and gets the next number.
4. The tenant gets a notification in the app.
5. Reminders go out on the chosen days.
6. After due date + grace days the bill becomes Overdue, and the late fee is added once.

### 6.6 Tenant pays by UPI and screenshot

1. Tenant taps Pay now on a bill or the deposit.
2. Sees the owner's UPI ID and QR, copies it or opens a UPI app, and pays.
3. Uploads the screenshot. The system reads the UTR and amount from it; the tenant checks them.
4. Sends it with the 12-digit UTR. The same UTR cannot be sent twice, and one bill has one waiting screenshot.
5. The owner sees it under To approve, with warnings if something does not match: payment not successful, UTR or amount changed, paid to another UPI ID, older than 7 days, or the screenshot could not be read.
6. Owner approves: payment, receipt and bill status are saved. Or rejects with a reason.
7. The tenant is told.

### 6.7 Tenant pays online with Razorpay (website)

1. Tenant chooses all dues, one bill or another amount.
2. Razorpay opens with the owner's name and logo. The money goes **directly to the owner's own Razorpay account**.
3. The server checks Razorpay's signature and records the payment. The oldest bill is paid first.
4. The receipt opens right away.
5. If the app closes in the middle, Razorpay's own message to the server records it, and a nightly check looks again at open payment links.
6. One Razorpay payment is never recorded twice.

### 6.8 Owner sends a payment link

1. Owner opens a bill and chooses Send payment link.
2. Copies it, or sends it by SMS or WhatsApp.
3. When the tenant pays, the bill is marked paid by itself.

### 6.9 Owner records cash, UPI, cheque or bank transfer

1. Owner opens the bill, chooses Record payment, and types amount, mode, reference and date.
2. More than the balance is refused.
3. A numbered receipt is made, the bill is updated, and an SMS receipt is sent if the plan allows it.
4. If it was a mistake: Reverse with a reason. The bill's balance goes back up.

### 6.10 Extra charges

- **Every month:** choose maintenance, water, electricity, parking or other, and a fixed amount or a rate per sq ft. It joins every rent bill from the chosen month. If that month's bill already exists, the charge gets its own bill at once.
- **One-time:** a separate bill is made now.

### 6.11 Complaint

1. Tenant or owner raises it. Status: **Open**.
2. Owner marks it **In progress**, then **Resolved**. Both chat in it. The tenant is told about changes.
3. Tenant rates it and it becomes **Closed**, or says not fixed and it becomes **Reopened**. The owner can also close it.

### 6.12 Notice

1. Owner writes it, picks who gets it and the channels.
2. The system checks that enough messages are left. If not, nothing is sent.
3. Tenants see it in the app; SMS and WhatsApp go out in the background and appear in the log.

### 6.13 Renewal or notice to vacate

1. Main tenant picks a date and adds a note. Only one request can wait at a time.
2. Owner approves or rejects with a note. The tenant is told.
3. Owner changes the lease or does the move-out on the flat page.

### 6.14 Police verification

1. Main tenant fills in 4 steps: personal details, present / previous / permanent address, family members, photo and ID scan.
2. Operator checks it and files it on the state police portal by hand.
3. Operator uploads the certificate, or rejects with a reason.
4. Tenant fixes a rejected one and sends it again.
5. Tenant and owner download the certificate.

### 6.15 Rent agreement

1. Owner fills in their details, witness 1, property documents and terms, and sends it. Status: **Waiting for tenant**.
2. Tenant checks the terms, adds their own details, witness 2, Aadhaar, PAN, photo and address proof. Status: **Submitted**.
3. Operator marks it **In process** and registers it on the state portal by hand.
4. Operator uploads the agreement (**Registered**), or rejects it and says whether owner or tenant must fix it.
5. Owner and tenant download it. The tenant never sees the owner's documents.

### 6.16 Move-out

1. Owner enters the end date, the deductions and how the refund is paid.
2. The lease ends and the flat becomes Vacant.
3. Unpaid bills for months after the move-out month are cancelled. Bills already made stay as they are.
4. The deposit first keeps the deductions, then pays this tenant's unpaid bills (oldest first), and the rest is the refund.
5. A settlement PDF shows it all, down to ₹0.00.
6. The tenant and family lose access at once, and their invites close.

### 6.17 Operator suspends or helps

- **Suspend an owner:** give a reason; everyone in that organization loses access until it is reactivated.
- **Disable a login:** that person cannot use the app until it is enabled again.
- **Remove a tenant account:** the number becomes free for a new invite; bills and payments stay.
- Every step is kept in the audit log with its reason.

## 7. Billing and money rules

- Only Indian rupees. All dates are Indian time.
- **Always a full month's rent**; no counting of days. If the move-in day is after the payment day, the first bill is due on the move-in day.
- Payment day 1 to 28. Lease grace days 0 to 15.
- One monthly bill per flat and month. Running the job twice never makes a second one.
- A cancelled monthly bill is not made again. Use a one-off bill instead.
- Bill numbers run per owner and financial year without gaps, for example `INV/2026-27/0001`. Receipts use `RCP`.
- Charge types: fixed amount; rate × sq ft; rate per unit (billed by hand on a one-off bill).
- Late fee: none, fixed ₹, or % of the unpaid balance. Added once per bill.
- A change of rent, payment day or grace days counts from the next bill.
- A bill with payments cannot be cancelled until they are reversed.
- Online part payment (Razorpay): at least ₹500 unless it clears the bill, and only if the owner allows part payments.
- A payment can never be more than the balance, and its date cannot be in the future.
- If money arrives twice (for example cash and online), it is written in the server log for a refund by hand.

Defaults for a new owner: due day 5, prefixes INV and RCP, no UPI ID, bill made 5 days before, 3 grace days, no late fee, reminders on at −3, 0, +3, +7 days.

## 8. Messages and notifications

| Event | In the app | SMS | WhatsApp |
|---|---|---|---|
| Tenant or family invite | – | automatic | owner shares by button |
| New bill | yes | – | – |
| Payment reminder | – | automatic | – |
| Payment received | yes | receipt SMS | – |
| Screenshot not accepted | yes | – | – |
| Payment link | – | if chosen | if chosen |
| Notice | yes | if chosen | if chosen |
| Complaint status or reply | yes | – | – |
| KYC approved or rejected | yes | – | – |
| Lease request decided | yes | – | – |
| Police verification decided | yes | – | – |
| Rent agreement steps | yes | – | – |
| Owner's sign-in code | – | yes | – |

- App notifications are for **tenants**. Owners see menu badges.
- SMS and WhatsApp count against the plan's monthly limit. Automatic messages over the limit are logged as failed.
- A failed message is tried up to 5 times.
- Reminders can be switched off for the whole organization or one flat, and a flat can have its own days. Paid and cancelled bills get none.
- WhatsApp works only after the WhatsApp account and its approved template are set up on the server.

## 9. Jobs that run by themselves

| Time (India) | Job |
|---|---|
| Every 10 seconds | Sends waiting messages and runs waiting jobs |
| 00:05 daily | Plans that ended go back to Free |
| 00:30 daily | Monthly bills |
| 00:45 daily | Overdue status and late fees |
| 02:00 daily | Removes personal details of accounts deleted 30 days ago |
| 02:00 Monday | Deletes message logs older than 1 year |
| 02:10 daily | Cleans the job history |
| 03:00 daily | Checks open Razorpay payment links of the last 30 days |
| 09:00 daily | Payment reminders |

A job that fails is tried again, and after 5 tries it appears on the operator's Failed jobs page.

## 10. Plans and limits

| Plan | Price per flat per month | Flats | SMS / WhatsApp per month |
|---|---|---|---|
| Free | ₹0 | 25 | 0 |
| Basic | ₹9 | 150 | 500 |
| Pro | ₹19 | No limit | 2,000 |
| Premium | ₹29 | No limit | 5,000 |

These are the starting values; the operator can change them.

What the plan really switches on today:

- **Basic and higher:** automatic monthly bills, payment reminders, SMS receipts, Razorpay payment links.
- **Free:** monthly bills with Generate now, no SMS or WhatsApp. A new lease still gets its first bill by itself.
- Adding flats over the limit is refused.

The plans also name features that do not exist yet. See section 15.

## 11. All statuses and choices

| Thing | Values |
|---|---|
| Flat | Vacant, Occupied, Maintenance |
| Flat type | 1RK, 1BHK, 2BHK, 3BHK, 4BHK, Shop, Office, Other |
| Occupant type | Tenant, Family, Owner living there |
| Occupant | Active, Moved out |
| Lease | Active, Ended, Terminated |
| Deposit | Pending, Held, Settled |
| Bill type | Monthly, One-off, Final |
| Bill | Unpaid, Partly paid, Paid, Overdue, Cancelled |
| Bill line | Rent, Maintenance, Water, Electricity, Parking, Other, Late fee |
| Payment mode | Cash, UPI, Cheque, Bank, Online, Deposit |
| Payment type | Bill, Deposit, Refund, Reversal |
| Payment screenshot | Waiting, Approved, Rejected |
| Payment link | Created, Paid, Expired, Cancelled |
| Expense | Repair, Electricity, Water, Salary, Tax, Cleaning, Security, Other |
| Complaint type | Plumbing, Electrical, Carpentry, Cleaning, Security, Lift, Painting, Appliance, Other |
| Complaint priority | Low, Medium, High, Urgent |
| Complaint | Open, In progress, Resolved, Closed, Reopened |
| Invite | Not signed in yet, Joined, Locked for 15 min, Revoked |
| KYC | Not submitted, Submitted, Approved, Rejected |
| Document | Aadhaar, PAN, Passport, Photo, Signature, ID proof, Police verification, Agreement, Other |
| Lease request | Renew, Vacate; waiting, approved, rejected |
| Police verification | Submitted, Verified, Needs changes |
| Rent agreement | Waiting for tenant, Submitted, In process, Registered, Rejected, Cancelled |
| Message | Queued, Sent, Delivered, Failed |
| Organization | Active, Suspended, Closed |

Some values are prepared in the database but nothing sets them today: lease Terminated, bill type Final, message Delivered and organization Closed.

## 12. Files, PDFs and Excel

- **PDFs:** bill, receipt, deposit settlement, every report.
- **Excel:** every report, and the flat import template.
- **ZIP:** all receipts of a tenant.
- **Uploads:** PDF up to 10 MB; JPG or PNG up to 5 MB; logo up to 2 MB.
- PDFs carry the owner's name and logo.

## 13. Safety and privacy

- Each owner's data is separate. Another owner, or a tenant of another flat, cannot read it.
- The apps can only read. Every change goes through the server, which checks who is asking.
- Files are private. Links to open them stop working after 15 minutes.
- ID numbers are stored as the **last 4 characters only**. The full number is only on the uploaded picture.
- The owner's Razorpay secrets are kept in an encrypted store and never shown again.
- Payments use locks and unique numbers, so a double tap does not record money twice.
- Changes to occupants, leases, deposits, charges, bills and payments are written in the audit log.
- Payment screenshots are sent to **OpenAI** to read the UTR and amount. Reading is limited to 10 tries an hour per person in the form. The owner always decides.

## 14. Technical overview

There are two versions of the same product in the repository:

| | Current version | New version |
|---|---|---|
| Apps | Flutter (`frontend/`) | React Native / Expo (`app/`) |
| Server | Java Spring Boot (`backend/`) | Supabase Edge Functions (`supabase/functions/`) |
| Database | Supabase Postgres | Supabase Postgres, new project |
| State | Built | Being finished: Android build, final checks and switch are still open |

Parts of the new version:

- **One app code** that builds the Android app and the three websites.
- **Three server functions:** `api` (all requests of the apps), `hooks` (Razorpay and SMS codes), `worker` (background jobs).
- **40 database tables** with row-level security.

Outside services: Supabase (database, login, files, live updates, schedules), SMS Gateway for Android (SMS), WhatsApp Cloud API, Razorpay (owner's own account), OpenAI (reading screenshots and meter photos), Google (owner sign-in).

Other documents: [PRD.md](PRD.md) (requirements), [architecture.md](architecture.md), [database.md](database.md), [uiux.md](uiux.md), [decisions.md](decisions.md).

## 15. Not built yet

**Apps**

- Push notifications on the phone when the app is closed
- iPhone app
- Razorpay inside the Android app (it uses UPI and screenshot)
- Hindi and Marathi for the owner and operator sites
- Delete account for owners inside the app
- Privacy policy link under More

**Owner side**

- Paying for or changing the subscription online
- Editing the own profile (name, phone, photo)
- Property photo
- Own expense categories
- Excel export of normal lists (only reports have it)
- Lists longer than 300 rows do not have pages
- The yearly rent increase is stored and shown, but does not change the rent by itself

**Future modules, only planned**

- Guard app: visitors, guest passes, parcels, vehicles, patrols, SOS
- Sub-admins with permissions; staff, attendance and salary; vendors
- Parking slots, water meters, shared bills
- UPI AutoPay, e-sign, move-in and move-out checklists, amenity booking
