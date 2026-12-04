> **Read-only source.** Text export of the original System Design (.docx in this folder). Do not edit. Where it differs from the docs in `docs/`, those win - see `decisions.md` ADR-016 (JWT claim `app_role` instead of `role`).

# Flat Management SaaS – System Design
Dec 2, 2026 · @trillionaire
## 1. Overview
A multi-tenant SaaS that lets flat owners run their properties, residents pay and raise issues from an app, and guards manage the gate. It is built in three phases on Supabase (database, auth, realtime, cron, queues, vault), a Spring Boot API, Cloudflare R2 for files and Flutter for the website and Android apps.
### Users
| User | Phase | App | Sign-in |
|---|---|---|---|
| Super Admin (SaaS operator) | 1 | Admin website | Email + password + TOTP two-factor |
| Owner Admin (paying customer) | 1 | Admin website | Email + password |
| Resident (tenant or family) | 2 | Resident Android app | Phone OTP (Twilio Verify) |
| Sub-admin / Manager | 3 | Admin website | Email invite + password |
| Guard | 3 | Guard Android app | Phone OTP (Twilio Verify) |

### Phases
| Phase | Delivers | Plans unlocked |
|---|---|---|
| 1 – Admin | Properties, flats, occupants, leases, rent and charges, automatic invoices, offline payments and Razorpay links, expenses, complaints, notices, SMS/WhatsApp reminders, dashboard, reports | Free, Basic |
| 2 – Residents | Resident app: bills and in-app payment, complaints with chat and rating, notices, documents, lease requests, family members, push notifications | Basic, Pro |
| 3 – Security & operations | Guard app (offline), visitor approval, passes, daily help, parcels, SOS, patrol, sub-admins, staff, vendors, parking, meter and shared billing, UPI AutoPay, e-sign agreements, move-in/out checklists, amenities | Pro, Premium |

### Non-functional requirements
| Requirement | Target |
|---|---|
| Data isolation | No organization can read another organization's data |
| Money accuracy | No rounding errors, no duplicate invoices or payments, no lost webhooks |
| Availability | 99.5% at launch |
| Latency | API p95 under 300 ms; visitor approval shown in under 2 s |
| Guard app | Works offline; syncs without duplicates |
| Data location | Database in India (Supabase Mumbai); files on R2 with an Asia-Pacific location hint |
| Scale | 1,000 organizations and 50,000 flats on two backend instances |

## 2. Tech stack (Supabase-first)
Supabase does everything it can do well; Spring Boot keeps only business logic and outside integrations, and Cloudflare R2 holds files. This replaces Flyway, JobRunr, a separate queue and a separate secrets store with Supabase features.
### What each Supabase feature does here
| Supabase feature | Used for | Phase |
|---|---|---|
| Postgres (Mumbai region) | All application data, constraints, indexes | 1 |
| Auth – email | Admin and sub-admin sign-up, email verification, password reset, invites | 1 |
| Auth – phone (Twilio Verify) | Resident and guard OTP login | 2 |
| Auth – MFA (TOTP) | Super Admin and optional Owner Admin two-factor | 1 |
| Auth – Custom Access Token Hook | Adds org_id, role and user_id to every JWT | 1 |
| Row Level Security | Tenant isolation for every table; protects direct reads and Realtime | 1 |
| Data API (PostgREST) | Read-only lists the apps fetch directly under RLS: notices, notifications, own invoices, visitor log | 1–3 |
| Realtime – Postgres Changes | Notifications, complaint chat, visitor entries, SOS alerts | 2–3 |
| Realtime – Presence | Which guards are online at each gate | 3 |
| Realtime – Broadcast | SOS siren to every guard device on the property | 3 |
| Cron (pg_cron) | Daily schedules: invoices, late fees, reminders, lease alerts, cleanups | 1 |
| Queues (pgmq) | Background work: PDFs, SMS, WhatsApp, push, imports, with retries | 1 |
| Vault | Per-organization secrets (owner's Razorpay keys, WhatsApp tokens) | 1 |
| Database functions and views | Invoice numbering, dashboard totals, report views | 1 |
| Materialized views + Cron refresh | Fast dashboard and monthly summaries | 1 |
| Full-text search + pg_trgm | Search flats, occupants, phone numbers, complaints | 1 |
| CLI migrations | Schema, RLS policies, functions and seed data in Git | 1 |
| Branching | A preview database per pull request | 1 |
| Supavisor pooler | Connection pooling for Spring Boot | 1 |
| Point-in-time recovery, backups | Restore to any second within the retention window | 1 |
| Logs Explorer, Security and Performance Advisors | Auth, API and database logs; RLS and index warnings | 1 |

### Full stack
| Layer | Technology |
|---|---|
| Admin website | Flutter Web on Firebase Hosting |
| Resident and guard apps | Flutter for Android (iOS later from the same code) |
| Backend API | Java 21, Spring Boot 3.x, modular monolith (Spring Modulith) |
| Database, auth, realtime, cron, queues, secrets | Supabase |
| ORM | Spring Data JPA (schema owned by Supabase migrations, validated by Hibernate) |
| File storage | Cloudflare R2 (S3 API, pre-signed URLs) |
| Email delivery for Auth | Custom SMTP (Resend or Amazon SES) |
| SMS and OTP | Twilio Verify (OTP via Supabase), Twilio Messaging (reminders, invites) |
| WhatsApp | Meta WhatsApp Cloud API |
| Payments | Razorpay (orders, payment links, webhooks, Route, AutoPay) |
| Push notifications | Firebase Cloud Messaging |
| PDF / Excel | OpenPDF / Apache POI |
| API docs and client | springdoc-openapi, generated Dart client |
| Backend hosting | Docker on Railway or Render, later AWS Mumbai |
| CI/CD | GitHub Actions, Supabase CLI, Fastlane |
| Error tracking | Sentry (Spring and Flutter) |

## 3. Architecture
Apps log in and read through Supabase, send every write to Spring Boot, and move files straight to R2; Spring talks to the database over SQL and to Razorpay, Twilio, WhatsApp and FCM.

![System architecture](system-architecture.png)
Only Spring Boot writes to the database. The apps write nothing directly; they read through the Data API and Realtime, which RLS limits to their own rows.
### Responsibilities
| Component | Does | Never does |
|---|---|---|
| Supabase Auth | Email sign-up and verification, password reset, phone OTP via Twilio Verify, MFA, JWTs with org_id and role | Store business roles (they come from public.users through the token hook) |
| Supabase Postgres + RLS | Single source of truth; isolation per organization, flat and property | — |
| Supabase Data API | Read-only lists for the apps under RLS | Accept writes from app users |
| Supabase Realtime | Push row changes, presence and broadcasts to apps | Accept writes from app users |
| Supabase Cron + Queues | Decide when jobs run; hold background work with retries | Call outside services (Spring does) |
| Supabase Vault | Hold per-organization secrets | Expose secrets to apps |
| Spring Boot | Every write, business rules, money, permissions, queue consumers, integrations, file URLs | Hold session state; own the schema |
| Cloudflare R2 | Store files | Serve private files without a signed URL |
| Flutter apps | UI, Supabase reads and Realtime, guard offline outbox | Write to the database or R2 without Spring's permission |

## 4. Multi-tenancy, auth and security
Every business row carries org_id, and isolation is enforced twice: by Supabase RLS for anything the apps read directly, and by a tenant filter in Spring for everything the API does.
### Tenant model
- organizations = one paying customer. Every business table has org_id.
- An organization has many properties; a property has blocks and flats.
- Residents reach data only through user_flats; guards and sub-admins only through user_properties.
### Isolation in two layers
| Layer | Mechanism |
|---|---|
| Supabase RLS (primary for direct reads and Realtime) | RLS on for every table. Policies read org_id and role from the JWT; residents are limited to their flats, guards to their properties |
| Spring Boot (primary for API) | org_id from the JWT goes into a request-scoped TenantContext; a Hibernate @Filter adds it to every query; loads by ID check ownership and return 404 on a mismatch |

Spring connects with a database role that bypasses RLS, so the Spring filter is mandatory, not optional.
Example policies:
-- helper functions read the JWT claims
create function auth_org() returns uuid language sql stable as
$$ select (auth.jwt() ->> 'org_id')::uuid $$;
create function auth_role() returns text language sql stable as
$$ select auth.jwt() ->> 'role' $$;

-- admins read their organization
create policy org_admin_read on invoices for select
  using (org_id = auth_org() and auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));

-- residents read invoices of their own flats
create policy resident_read on invoices for select
  using (flat_id in (select flat_id from user_flats where user_id = auth.uid()));

-- notifications: only your own
create policy own_notifications on notifications for select
  using (user_id = auth.uid());

-- no insert/update/delete policies for app users: all writes go through Spring
### Authentication
| Who | Flow |
|---|---|
| Owner Admin | supabase.auth.signUp(email, password) → confirmation email through custom SMTP → signInWithPassword |
| Sub-admin | Spring calls auth.admin.inviteUserByEmail → user sets a password from the invite link |
| Resident, Guard | signInWithOtp(phone) → Twilio Verify SMS → verifyOTP |
| Super Admin | Email + password + Supabase MFA (TOTP), enforced by an aal2 check |

- Custom Access Token Hook: a Postgres function reads public.users and adds org_id, role and user_id claims to every JWT.
- Spring validates JWTs as an OAuth2 resource server against the Supabase JWKS endpoint and maps the claims to roles and TenantContext.
- Flutter sends the same JWT to Spring (Authorization: Bearer) and uses it for Data API reads and Realtime.
### Onboarding flows
| Flow | Steps |
|---|---|
| Admin sign-up | Email sign-up → confirm → POST /onboarding creates organization, OWNER_ADMIN user, settings and Free plan → refreshSession so the JWT has the new claims |
| Resident invite (P2) | Admin calls POST /occupants/{id}/invite → Twilio SMS with the Play Store link → resident logs in by OTP → POST /me/claim-invite matches the phone, creates the RESIDENT user and user_flats → refreshSession |
| Guard (P3) | Admin creates the guard with phone and property → guard logs in by OTP → role already set |
| Sub-admin (P3) | Admin invites by email with permissions and properties → sets password → permissions apply |

### Roles
| Role | Scope |
|---|---|
| SUPER_ADMIN | All organizations, through separate operator screens |
| OWNER_ADMIN | Whole organization |
| SUB_ADMIN | Organization, limited by user_permissions and user_properties |
| RESIDENT | Flats in user_flats |
| GUARD | Gate features for properties in user_properties |

### Security checklist
- Supabase service_role key, database password, R2 keys, Razorpay secret and Twilio token live only on the backend.
- Flutter apps hold only the Supabase URL and the publishable (anon) key.
- Per-organization secrets (an owner's own Razorpay keys) are stored in Supabase Vault and read only by Spring.
- App users get no insert, update or delete RLS policies; every write goes through Spring.
- R2 is private; pre-signed upload URLs expire in 5 minutes, download URLs in 15; object keys are random UUIDs.
- Razorpay webhooks are verified by HMAC; Twilio callbacks by X-Twilio-Signature; payment IDs are unique.
- Rate limits: Supabase Auth limits for OTP and sign-in; Bucket4j on Spring's public and webhook endpoints.
- Personal data: ID numbers stored as last 4 digits only; logs never hold OTPs, tokens or full phone numbers.
- Audit log for every change to money, leases and occupants.
- Account deletion: soft delete, then anonymize after 30 days (India DPDP Act).
- Run the Supabase Security Advisor before each release; it flags tables without RLS.
## 5. Backend design (Spring Boot)
One Spring Boot application, split into modules that talk only through public services. It owns every write, all money logic and all outside integrations; it does not own the schema, which lives in Supabase migrations.
### Modules
com.flatapp
├── common/        BaseEntity, TenantContext, TenantFilter, ApiError, Money,
│                  PageResponse, AuditListener, Idempotency
├── config/        Security (Supabase JWKS), OpenAPI, R2 client, CORS
├── queue/         pgmq consumer (polls Supabase Queues), job dispatch, retries
├── platform/      organizations, plans, @RequiresFeature, super admin
├── auth/          onboarding, /me, invites, roles, permissions
├── property/      properties, blocks, flats, Excel import
├── occupant/      occupants, leases, deposits, documents
├── billing/       flat charges, invoice generation, late fees
├── payment/       payments, Razorpay orders, links, webhooks, receipts
├── expense/
├── complaint/     complaints, attachments, comments, ratings, assignment
├── notice/
├── notification/  Twilio, WhatsApp, FCM, in-app rows; message_logs
├── report/        report exports (reads Supabase views), PDF and Excel
├── file/          R2 pre-signed URLs and access checks
├── resident/      (P2) resident actions, family, lease requests, devices
├── gate/          (P3) visitors, entries, passes, daily help, parcels, SOS, patrol, sync
├── staff/         (P3) staff, attendance, vendors
├── parking/       (P3)
├── utility/       (P3) meter readings, shared bills
├── lease/         (P3) templates, e-sign, checklists, AutoPay, rent increases
└── amenity/       (P3)
Each module has api/ (controllers, DTOs as Java records), service/, repo/ and domain/. A Spring Modulith verification test fails the build if one module reaches into another's internals.
### What lives in Spring vs Supabase
| Concern | Where | Why |
|---|---|---|
| Writes, validation, permissions | Spring | One place for business rules |
| Money (invoices, payments, settlements) | Spring, in transactions | Testable Java, row locks, idempotency |
| Simple read lists for apps | Supabase Data API + RLS | No backend code, fast |
| Dashboard totals, report data | Supabase views and materialized views | Computed next to the data |
| Invoice and receipt numbers | Supabase function next_number(org, type) | Atomic, one place |
| Schedules | Supabase Cron | No scheduler in Spring |
| Background work | Supabase Queues, consumed by Spring | Retries and visibility timeouts built in |
| Integrations (Razorpay, Twilio, WhatsApp, FCM, R2) | Spring | Secrets stay server-side |

### Standards
| Topic | Rule |
|---|---|
| Money | BigDecimal ↔ numeric(12,2); round HALF_UP per invoice line |
| IDs | uuid default gen_random_uuid(); guard app sends its own client_uuid |
| Time | timestamptz in UTC; billing dates as date; business timezone Asia/Kolkata |
| Deletes | Soft delete (deleted_at) + @SQLRestriction |
| Concurrency | @Version on invoices, payments, leases; SELECT … FOR UPDATE when paying |
| Errors | {code, message, field, traceId} |
| Lists | ?page=&size=&sort= → {items, page, size, total} |
| Idempotency | Idempotency-Key header on payment, invoice and sync endpoints |
| Plan gating | @RequiresFeature(Feature.GATE) aspect + flat-limit check on create |
| Validation | Bean Validation on request DTOs |
| Schema | spring.jpa.hibernate.ddl-auto=validate; never generated by Hibernate |
| DB connection | Supavisor session mode (port 5432), Hikari pool of about 10 per instance |

## 6. Database design (Supabase Postgres)
About 62 tables across three phases, all in the public schema with RLS on. Every business table has: id uuid primary key default gen_random_uuid(), org_id uuid not null, created_at, updated_at, created_by, deleted_at, version, and an index on org_id. File references are stored as R2 object keys (*_key), never URLs.
### Phase 1 (about 22 tables)
| Table | Key columns | Constraints and notes |
|---|---|---|
| organizations | name, plan_code, plan_valid_till, status | Tenant root (no org_id) |
| plans, plan_features | code, price_per_flat, max_flats / plan_code, feature | Seed data |
| users | id (= auth.users.id), org_id, role, name, email, phone, auth_method, photo_key, active | Unique email and phone where not null; read by the token hook |
| org_settings | due_day, grace_days, late_fee_type, late_fee_value, reminder_offsets int[], invoice_prefix, receipt_prefix, upi_id, bank_details jsonb, logo_key | One row per org; payment secrets in Vault, referenced by vault secret id |
| number_sequences | org_id, seq_type, fy, next_value | Primary key (org_id, seq_type, fy); used by next_number() |
| properties | name, address, city, state, pincode, photo_key |  |
| blocks | property_id, name | Unique (property_id, name) |
| flats | property_id, block_id, number, floor, type, area_sqft, status | Unique (property_id, block_id, number); trigram index on number |
| occupants | flat_id, name, phone, email, kind, members_count, id_proof_type, id_proof_last4, status, user_id (P2) | Index (flat_id, status); full-text on name, phone |
| leases | flat_id, occupant_id, start_date, end_date, monthly_rent, deposit_amount, rent_increase_pct, status | One ACTIVE lease per flat (partial unique index) |
| deposits | lease_id, amount, received, refunded, deductions jsonb, status |  |
| occupant_documents | occupant_id, doc_type, file_key, status, uploaded_by |  |
| flat_charges | flat_id, charge_type, calc (FIXED, PER_SQFT, PER_UNIT), rate, active_from, active_to |  |
| invoices | flat_id, occupant_id, lease_id, invoice_no, kind, period, issue_date, due_date, subtotal, late_fee, discount, total, amount_paid, status, pdf_key, cancel_reason | Unique (flat_id, period) where kind = MONTHLY; unique (org_id, invoice_no) |
| invoice_items | invoice_id, charge_type, description, qty, rate, amount | One LATE_FEE line per invoice (partial unique) |
| payments | invoice_id, occupant_id, amount, mode, reference, paid_at, receipt_no, receipt_key, source, gateway_payment_id | Unique gateway_payment_id; check amount > 0 |
| payment_links | invoice_id, gateway_link_id, short_url, status |  |
| expenses | property_id, category, amount, expense_date, vendor_name, note, bill_key | Index (org_id, expense_date) |
| complaints | flat_id, raised_by, category, priority, title, description, status, assigned_to, resolved_at | Index (org_id, status) |
| complaint_attachments | complaint_id, file_key |  |
| notices, notice_targets | title, body, audience, property_id, channels[], published_at / notice_id, flat_id |  |
| message_logs | channel, recipient, template, status, provider_msg_id, related_type, related_id, error | Delivery tracking and message quota |
| audit_logs | user_id, entity, entity_id, action, before, after, at | Insert-only; written by triggers on money tables |

Supabase views and functions in Phase 1: next_number(org, type, fy); v_flat_balance (dues per flat); mv_monthly_summary (billed, collected, pending, expenses per property per month, refreshed by Cron); v_defaulters; custom_access_token_hook(event).
### Phase 2 (+10 tables)
| Table | Key columns |
|---|---|
| resident_invites | occupant_id, phone, expires_at, accepted_at |
| user_flats | user_id, flat_id, relation — the source of resident access in RLS |
| family_members | occupant_id, name, relation, phone, user_id |
| complaint_comments | complaint_id, author_id, body, file_keys[] (Realtime) |
| complaint_ratings | complaint_id (unique), rating, feedback |
| device_tokens | user_id, fcm_token (unique), last_seen |
| notifications | user_id, type, title, body, data jsonb, read_at (Realtime) |
| notice_reads | notice_id, user_id, read_at |
| lease_requests | lease_id, type (RENEW, VACATE), requested_date, status, decided_by |
| payment_orders | invoice_id, user_id, amount, gateway_order_id (unique), status |

### Phase 3 (+30 tables)
| Group | Tables |
|---|---|
| Access | user_permissions, user_properties |
| Gate | guard_shifts, visitors, visitor_entries (Realtime, unique client_uuid), preapproved_passes, daily_helps, daily_help_flats, daily_help_attendance, parcels, sos_alerts (Realtime), patrol_checkpoints, patrol_logs |
| Staff | staff, staff_attendance, vendors, complaint_assignments |
| Parking | vehicles, parking_slots, vehicle_logs |
| Utilities | meter_readings (unique flat + type + period), shared_bills, shared_bill_splits |
| Lease | autopay_mandates, lease_templates, lease_documents, move_checklists, checklist_items |
| Amenities | amenities, amenity_bookings (exclusion constraint: no overlapping bookings) |

Every table the guard app writes offline has client_uuid unique.
### Core relationships
organizations ─< properties ─< blocks ─< flats
flats ─< occupants ─< leases ── deposits
flats ─< flat_charges          flats ─< invoices ─< invoice_items
invoices ─< payments           flats ─< complaints ─< complaint_comments
users >─< flats (user_flats)   flats ─< visitor_entries >─ visitors
## 7. File storage (Cloudflare R2)
Files live in two R2 buckets and move directly between the apps and R2 through pre-signed URLs that Spring issues after a permission check; Supabase stores only the object key. R2 is the one non-Supabase store, chosen for its zero download fees (Supabase Storage is the drop-in alternative; see the decision log).
### Buckets
| Bucket | Access | Contents |
|---|---|---|
| flatapp-private | Pre-signed URLs only | Documents, invoices, receipts, complaint, expense, meter and gate photos, agreements |
| flatapp-public | Custom domain cdn.yourdomain | Organization logos, property photos |

### Object keys
documents/{org_id}/occupants/{occupant_id}/{uuid}.pdf
complaints/{org_id}/{complaint_id}/{uuid}.jpg
expenses/{org_id}/{expense_id}/{uuid}.jpg
invoices/{org_id}/{yyyy}/{invoice_no}.pdf
receipts/{org_id}/{yyyy}/{receipt_no}.pdf
gate/{org_id}/{property_id}/{yyyy-mm}/{uuid}.jpg
meters/{org_id}/{flat_id}/{period}/{uuid}.jpg
agreements/{org_id}/{lease_id}/{uuid}.pdf
branding/{org_id}/logo.png            (public bucket)
### Upload and download
- Flutter calls POST /files/upload-url with purpose, entityId, contentType and size.
- Spring checks role, entity ownership, type and size, then returns a pre-signed PUT URL (5 minutes) and the object key.
- Flutter PUTs the bytes straight to R2.
- Flutter saves the key through the normal API (for example bill_key on the expense).
- To view, Flutter calls GET /files/download-url?key=…; Spring checks the org prefix and access, then returns a pre-signed GET URL (15 minutes).
- Spring itself uploads generated PDFs (invoices, receipts, settlements) with S3Client.putObject.
### Setup
- Spring uses AWS SDK v2 S3Client and S3Presigner with endpoint https://<ACCOUNT_ID>.r2.cloudflarestorage.com and region auto.
- R2 API token scoped to these two buckets only, stored on the backend.
- Bucket CORS allows PUT and GET from the admin website domain.
- Lifecycle rule removes unfinished multipart uploads after 1 day.
- Limits: images up to 5 MB (compressed in the app), PDFs up to 10 MB.
## 8. Key flows
Every flow that touches money is safe to run twice: unique constraints stop duplicates, and webhooks are the source of truth for online payments.
### 8.1 Monthly invoice generation (P1)
- Supabase Cron at 00:30 IST runs select pgmq.send('jobs', '{"type":"GENERATE_INVOICES"}').
- Spring's queue consumer reads the message and, for each active organization whose generation day is today (due_day minus N days), loads flats with an active lease in batches of 200.
- Per flat, in one transaction: build lines from the lease rent (pro-rated in the first month) and flat_charges (plus meter readings and shared-bill splits in P3); get invoice_no from next_number(); insert with on conflict (flat_id, period) do nothing.
- For each new invoice, Spring queues PDF and NOTIFY messages; the PDF goes to R2 and the resident gets SMS, WhatsApp or push.
- The message is deleted from the queue only after success; a failure becomes visible again after the visibility timeout and is retried (max 5 tries, then moved to a dead-letter queue).
Admins can run the same job by hand with POST /billing/generate for one property and period.
### 8.2 Overdue and late fee (P1)
Cron at 01:00 runs a SQL function that marks UNPAID or PARTIAL invoices OVERDUE when due_date + grace_days < today, and inserts one LATE_FEE line per invoice (partial unique index stops a second one). No Spring code needed.
### 8.3 Reminders (P1)
Cron at 09:00 runs a SQL function that finds invoices matching each reminder offset (for example −3, 0, +3, +7 days) and sends one NOTIFY message per invoice to the queue. Spring sends Twilio SMS or WhatsApp, writes message_logs, and Twilio or Meta status callbacks update delivery status.
### 8.4 Offline payment (P1)
POST /payments → lock the invoice row → check amount is at most the amount due → insert payment with receipt_no from next_number() → update amount_paid and status → queue receipt PDF and notification. One transaction.
### 8.5 Online payment (P1 link, P2 in-app)
- P1: admin calls POST /payments/link → Razorpay Payment Link → sent by SMS or WhatsApp.
- P2: resident app calls POST /payments/orders → Razorpay order → razorpay_flutter checkout → POST /payments/verify for a fast screen update.
- Both: Razorpay webhook (payment.captured or payment_link.paid) → POST /webhooks/razorpay → HMAC check → if gateway_payment_id is new, run the 8.4 logic → always answer 200.
- Nightly Cron queues a reconciliation job that asks Razorpay about orders and links still unpaid on our side.
Money goes straight to the owner's bank through Razorpay Route linked accounts; an owner's own keys, if used, sit in Supabase Vault.
### 8.6 Complaint lifecycle (P1–P2)
OPEN → IN_PROGRESS (assigned) → RESOLVED → the resident rates it (CLOSED) or reopens it (REOPENED). Each change inserts a notifications row; the resident app sees it through Realtime and Spring sends an FCM push for when the app is closed.
### 8.7 Visitor approval (P3)
- Guard app: POST /gate/entries with client_uuid, flat, visitor and photo_key.
- Spring inserts visitor_entries as PENDING, inserts notifications and sends a high-priority FCM push to the flat's residents.
- Resident app, subscribed to visitor_entries for its flats through Realtime, shows Approve / Reject and calls POST /gate/entries/{id}/decision.
- Guard app, subscribed to its property's visitor_entries, sees the result in under 2 seconds.
- Spring sends a delayed queue message (60 seconds); if the entry is still PENDING it becomes NO_RESPONSE and the guard can call the resident or override (logged).
### 8.8 Guard offline sync (P3)
- The guard app stores entries in a drift (SQLite) outbox with a client_uuid made on the phone.
- Online again: POST /gate/sync with entries, attendance, parcels, patrol and vehicle logs; the server inserts with on conflict (client_uuid) do nothing and returns ids and statuses.
- The app refreshes its offline cache of passes, daily helps and flats straight from the Supabase Data API (RLS limits it to the guard's property).
- Entries made offline are marked manual and not approved, for admin review.
### 8.9 SOS (P3)
Resident taps SOS → POST /sos → Spring inserts sos_alerts and sends a Realtime Broadcast to the property's guard channel (full-screen siren), FCM to the admin and Twilio SMS to emergency contacts → a guard acknowledges → the resident sees that help is coming. Realtime Presence shows which guards are online.
### 8.10 Move-out and settlement (P1 basic, P3 full)
Lease ENDED → pro-rated final invoice → deposit minus dues minus deductions (P3 checklist charges) → refund payment → settlement PDF to R2 → flat VACANT → occupant MOVED_OUT → user_flats removed, so RLS cuts the resident's access at once.
## 9. API design
Writes and business actions go to Spring at /api/v1 (REST, OpenAPI); simple read-only lists come straight from the Supabase Data API under RLS. CRUD = list, get, create, update, soft delete.
### Read directly from Supabase (no Spring endpoint)
| App | Tables / views read through supabase-flutter |
|---|---|
| Admin website | notices, message_logs, audit_logs, v_flat_balance, v_defaulters, mv_monthly_summary (dashboard) |
| Resident app | invoices and invoice_items (own flats), payments (own), notices, notifications, complaints and complaint_comments (own), lease (own) |
| Guard app | preapproved_passes, daily_helps, flats (own property) for the offline cache; visitor_entries (own property) |

### Phase 1 (Spring)
POST /onboarding                 GET/PUT /me          GET/PUT /settings
CRUD /properties  /properties/{id}/blocks  /flats     POST /flats/import
CRUD /occupants  /leases  /deposits                    POST /leases/{id}/end
CRUD /occupants/{id}/documents
POST /files/upload-url           GET /files/download-url
CRUD /flats/{id}/charges
GET  /invoices/{id}/pdf          POST /invoices (ad hoc)  POST /invoices/{id}/cancel
POST /billing/generate
POST /payments  GET /payments/{id}/receipt  POST /payments/link
POST /webhooks/razorpay   POST /webhooks/twilio/status   POST /webhooks/whatsapp
CRUD /expenses   CRUD /complaints  PATCH /complaints/{id}/status
CRUD /notices    POST /notices/{id}/send
GET  /reports/{type}?format=pdf|xlsx
GET  /subscription
### Phase 2 (Spring)
POST /occupants/{id}/invite      POST /me/claim-invite
GET  /resident/invoices/{id}/pdf
POST /payments/orders            POST /payments/verify
POST /resident/complaints        POST /complaints/{id}/comments|rating|reopen
POST /notices/{id}/read          POST /notifications/read-all
POST /resident/documents         POST /resident/lease-requests
CRUD /resident/family            POST/DELETE /devices
Admin: PATCH /lease-requests/{id}   PATCH /documents/{id}/review
### Phase 3 (Spring)
Admin:    CRUD /users (sub-admins, guards)  PUT /users/{id}/permissions|properties
          CRUD /staff /staff/attendance /vendors  POST /complaints/{id}/assign
          CRUD /vehicles /parking-slots  CRUD /meter-readings  POST /meter-readings/import
          CRUD /shared-bills  POST /shared-bills/{id}/split
          CRUD /lease-templates  POST /leases/{id}/agreement|esign|settlement
          CRUD /leases/{id}/checklists  POST /autopay/mandates
          CRUD /amenities  PATCH /amenity-bookings/{id}
Guard:    POST /gate/entries  PATCH /gate/entries/{id}/exit  POST /gate/passes/verify
          POST /gate/daily-help/{id}/check-in|check-out
          POST /gate/parcels  POST /gate/parcels/{id}/collect
          POST /gate/vehicle-logs  POST /gate/patrol  POST /gate/shifts/start|end
          POST /gate/sync  PATCH /sos/{id}/ack
Resident: POST /gate/entries/{id}/decision  CRUD /resident/passes|daily-helps
          POST /sos  POST /resident/amenity-bookings  POST /resident/meter-readings
## 10. Scheduled jobs and queues (Supabase Cron + Queues)
Supabase Cron decides when work happens; pure-SQL jobs run inside the database, and anything that calls an outside service is put on a Supabase Queue that Spring consumes.
### Queues
| Queue | Messages | Consumer |
|---|---|---|
| jobs | GENERATE_INVOICES, RECONCILE_RAZORPAY, AUTOPAY_SYNC, RENT_INCREASE, LEASE_ALERTS | Spring |
| notify | SMS, WHATSAPP, PUSH, EMAIL sends | Spring |
| documents | INVOICE_PDF, RECEIPT_PDF, SETTLEMENT_PDF, EXCEL_IMPORT, REPORT_EXPORT | Spring |
| gate_timeouts | VISITOR_NO_RESPONSE (sent with a 60-second delay) | Spring |
| *_dlq | Messages that failed 5 times | Shown to Super Admin |

Spring polls each queue with pgmq.read (visibility timeout 60 s, batch of 20). It calls pgmq.delete on success; on failure the message reappears after the timeout. read_ct over 5 → pgmq.archive and a copy to the dead-letter queue. Several Spring instances can consume safely because a read message is hidden from others.
### Cron schedule (Asia/Kolkata)
| Job | When | Runs as | Phase |
|---|---|---|---|
| Queue invoice generation | Daily 00:30 | SQL: pgmq.send('jobs', GENERATE_INVOICES) | 1 |
| Overdue + late fee | Daily 01:00 | SQL function, no Spring | 1 |
| Refresh dashboard summaries | Daily 02:00 and hourly 08:00–22:00 | refresh materialized view concurrently | 1 |
| Reminders | Daily 09:00 | SQL function → notify queue | 1 |
| Razorpay reconciliation | Daily 03:00 | jobs queue | 1 |
| Plan expiry and limits | Daily 04:00 | SQL function | 1 |
| Lease expiry alerts (60/30/7 days) | Daily 10:00 | SQL → notify queue | 2 |
| Expire invites and passes | Hourly | SQL function | 2–3 |
| AutoPay sync | Daily 05:00 | jobs queue | 3 |
| Yearly rent increase | Daily 00:15 | jobs queue | 3 |
| Purge old audit and message logs (after 2 years) | Weekly | SQL function | 1 |

pg_cron runs in UTC, so each schedule is written in UTC (00:30 IST = 19:00 UTC of the previous day).
## 11. Notifications
One NotificationService in Spring picks the channels for each event from org settings and user preferences, then puts one message per channel on the notify queue; in-app notifications are rows that reach the apps through Supabase Realtime.
| Event | In-app (Realtime) | Push (FCM) | SMS (Twilio) | WhatsApp | Phase |
|---|---|---|---|---|---|
| INVOICE_CREATED | Yes | Yes | Optional | Yes | 1 |
| PAYMENT_RECEIVED | Yes | Yes | Optional | Yes | 1 |
| DUE_REMINDER / OVERDUE | Yes | Yes | Yes | Yes | 1 |
| NOTICE | Yes | Yes | Optional | Optional | 1 |
| COMPLAINT_UPDATE | Yes | Yes | No | No | 1 |
| RESIDENT_INVITE | No | No | Yes | Optional | 2 |
| LEASE_EXPIRY | Yes | Yes | No | Yes | 2 |
| VISITOR_AT_GATE | Yes | Yes (high priority) | No | No | 3 |
| PARCEL | Yes | Yes | No | No | 3 |
| SOS | Broadcast to guards | Yes | Yes (emergency contacts) | No | 3 |

Phase 1 has no resident app, so in-app and push go to admins only; residents get SMS and WhatsApp.
- WhatsApp messages use Meta-approved templates; SMS in India needs DLT registration of the sender ID and templates, added in Twilio.
- Every SMS and WhatsApp send writes message_logs and counts against the plan's message quota (add-on packs).
- Twilio and Meta delivery callbacks update message_logs.status.
## 12. Frontend (Flutter)
One Flutter monorepo builds the admin website and both Android apps, sharing auth, the Supabase client, the generated API client and the UI kit.
### Monorepo (Melos)
frontend/
├── apps/
│   ├── admin_web/      Flutter Web → Firebase Hosting      (P1)
│   ├── resident_app/   Android → Play Store                (P2)
│   └── guard_app/      Android → Play Store                (P3)
└── packages/
    ├── core/           Supabase init, auth state, Data API repositories,
    │                   Realtime helpers, dio + token interceptor,
    │                   error mapping, formatters (₹, IST)
    ├── api_client/     generated from Spring OpenAPI (dart-dio)
    └── ui_kit/         theme, forms, tables, status chips, empty states
### Packages
| Need | Package |
|---|---|
| Auth, Data API reads, Realtime | supabase_flutter |
| Spring API calls | dio + generated client |
| State | flutter_riverpod |
| Routing and login guards | go_router |
| Tables, charts | data_table_2, fl_chart |
| Payments | razorpay_flutter (Android); Payment Links on web |
| Push | firebase_messaging, flutter_local_notifications |
| Camera, compression, QR | image_picker, flutter_image_compress, mobile_scanner |
| Offline (guard) | drift, connectivity_plus |
| Files | http PUT to pre-signed URL; url_launcher or printing to view |
| Languages | flutter_localizations + ARB (English, Hindi, Marathi) |
| Errors | sentry_flutter |

### Patterns
- Auth state: supabase.auth.onAuthStateChange → Riverpod provider → go_router redirect to login, onboarding or home.
- Reads: repositories call supabase.from('invoices').select() with RLS doing the filtering; writes call Spring through dio.
- Spring calls: a dio interceptor adds the Supabase access token; on 401 it refreshes the session and retries once.
- Realtime: supabase.channel(...).onPostgresChanges(table: 'notifications', filter: user_id = uid) updates Riverpod state.
- Admin website: responsive layout (sidebar on desktop, drawer on tablet), built with flutter build web --wasm; a separate static landing page handles SEO.
### Screens
| App | Screens |
|---|---|
| Admin website (P1) | Login, Sign up, Verify email, Reset password, Onboarding, Dashboard, Properties, Property form, Flats grid, Flat form, Flat detail, Occupants, Occupant form, Lease and move-out, Invoices, Invoice detail, Record payment, Payments, Expenses, Expense form, Complaints, Complaint form, Notices, Reports, Settings, Subscription |
| Admin website (P2 additions) | Resident invites, Lease requests, Document review |
| Admin website (P3 additions) | Users and permissions, Staff, Vendors, Parking, Meter readings, Shared bills, Lease templates, Checklists, Amenities, Gate reports |
| Resident app (P2) | OTP login, Home, Bills, Bill detail and pay, Receipt, Payment history, Complaints, Raise complaint, Complaint chat, Notices, Documents, Lease, Family, Profile, Settings |
| Resident app (P3 additions) | Visitor approval pop-up, Passes, Daily help, Parcels, SOS, Amenity booking, Meter reading |
| Guard app (P3) | OTP login, Shift start, Home, New visitor, Waiting for approval, Visitor log, Pass verify (QR / OTP), Daily help check-in, Parcels, Vehicles, Patrol scan, SOS alerts, Sync status |

## 13. Deployment, monitoring and testing
One GitHub repository holds the Supabase project, the backend and the Flutter apps; the Supabase CLI deploys the database first, then the backend and apps follow.
### Repository
repo/
├── supabase/     config.toml, migrations/ (tables, RLS, functions, cron, queues),
│                 seed.sql, tests/ (pgTAP RLS tests)
├── backend/      Spring Boot (Gradle) + Dockerfile
└── frontend/     Flutter (Melos)
### Pipelines (GitHub Actions)
| Pipeline | Steps |
|---|---|
| Database PR | Supabase Branching creates a preview database; migrations and pgTAP RLS tests run against it |
| Database main | supabase db push to staging → manual approval → prod |
| Backend PR | Unit tests, Testcontainers tests (Supabase Postgres image with migrations applied), Modulith check, build |
| Backend main | Docker image → staging → smoke test → manual approval → prod |
| Admin website | flutter build web → Firebase Hosting (preview channel per PR, live on main) |
| Android apps | Tag → Fastlane → Play Console (internal → closed → production) |

Migrations only add or widen; a column is removed one release after the code stops using it.
### Environments
| Environment | Supabase | Backend | Website | R2 |
|---|---|---|---|---|
| Dev | Local Supabase CLI (supabase start) | Local | flutter run -d chrome | Dev bucket |
| Preview | Branch per PR | — | Firebase preview | Dev bucket |
| Staging | Separate project | Railway or Render | Firebase staging site | Staging buckets |
| Prod | Pro plan, Mumbai, point-in-time recovery | Railway or Render × 2, later AWS ECS Mumbai | Firebase live | Prod buckets |

### Configuration
- Backend: DB_URL (Supavisor session mode), SUPABASE_URL, SUPABASE_SERVICE_KEY, SUPABASE_JWKS_URL, R2_ACCOUNT_ID, R2_ACCESS_KEY, R2_SECRET_KEY, R2_PRIVATE_BUCKET, R2_PUBLIC_BUCKET, R2_PUBLIC_URL, RAZORPAY_KEY_ID, RAZORPAY_KEY_SECRET, RAZORPAY_WEBHOOK_SECRET, TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, TWILIO_MESSAGING_SERVICE_SID, WA_TOKEN, WA_PHONE_ID, FCM_CREDENTIALS, SENTRY_DSN.
- Supabase dashboard or config.toml: Twilio Verify credentials, SMTP credentials, redirect URLs, Custom Access Token Hook, MFA, Cron and Queues extensions.
- Flutter: SUPABASE_URL, SUPABASE_ANON_KEY, API_BASE_URL, SENTRY_DSN via --dart-define.
### Monitoring
| What | Tool |
|---|---|
| Errors | Sentry for Spring and Flutter, linked by traceId |
| Database, Auth, API logs | Supabase Logs Explorer |
| Slow queries, missing indexes, RLS gaps | Supabase Performance and Security Advisors, query performance report |
| Cron runs | cron.job_run_details table, failed runs alerted |
| Queue health | Queue length and dead-letter count, shown to Super Admin |
| Uptime | Spring Actuator /health + Better Stack or UptimeRobot |
| Backups | Daily backups + point-in-time recovery (Supabase Pro) |

Alerts: invoice job failure, any dead-letter message, webhook signature failures, message failure rate over 5%, error spike.
### Testing
| Level | What |
|---|---|
| Database (pgTAP) | RLS: a resident cannot read another flat; a user cannot read another org; app users cannot write |
| Unit (JUnit) | Pro-rating, late fees, bill splits, settlement maths, permissions |
| Integration (Testcontainers) | No duplicate invoices, duplicate webhooks, sync idempotency, queue retries, tenant isolation on every endpoint (404 across orgs) |
| Contract | OpenAPI checked in CI; Dart client regenerated |
| Flutter | flutter_test widget tests; integration_test + Patrol for login, payment and visitor flows |
| Manual before release | Razorpay test mode, Twilio test numbers, offline guard scenarios |

## 14. Scaling, cost, phase map and decisions
The launch setup costs roughly ₹4,000–5,000 a month and grows by upgrading Supabase compute and adding Spring instances, not by adding new services.
### Scaling path (act only when the trigger happens)
| Trigger | Action |
|---|---|
| Spring CPU over 70% | Add instances (stateless; queues are safe with many consumers) |
| Slow dashboard | More materialized views, refreshed more often by Cron |
| Database load | Upgrade Supabase compute; add a read replica for reports and Data API reads |
| Large reports | Generate through the documents queue → R2 → download link |
| High message volume | Separate Spring worker deployment that only consumes queues |
| Enterprise data isolation | Dedicated Supabase project and R2 buckets for that client |

### Monthly cost at launch (approximate, from memory; check current prices)
| Item | Approx. |
|---|---|
| Supabase Pro (includes Cron, Queues, Vault, Realtime, PITR add-on extra) | about $25 (₹2,100) + compute add-ons |
| Spring Boot (Railway or Render, 2 small instances) | ₹1,500–2,500 |
| Cloudflare R2 (under 10 GB, no download fees) | ₹0–150 |
| Firebase Hosting + FCM | Free tier |
| SMTP (Resend or SES) | Free tier at first |
| Twilio, WhatsApp | Pay per message, passed to customers through quotas and add-ons |

### Phase delivery map
|  | Phase 1 | Phase 2 | Phase 3 |
|---|---|---|---|
| Apps | Admin website | + Resident app | + Guard app |
| Supabase used | Postgres, Auth (email, MFA, token hook), RLS, Data API, Cron, Queues, Vault, views, Branching | + Auth phone OTP (Twilio), Realtime Postgres Changes | + Realtime Presence and Broadcast |
| Spring modules | platform, auth, property, occupant, billing, payment, expense, complaint, notice, notification, report, file, queue | resident, devices, comments, ratings, lease requests, in-app payments | gate, staff, parking, utility, lease, amenity, sub-admin permissions |
| Tables | about 22 | +10 | +30 |
| Pricing plans | Free, Basic | Basic, Pro | Pro, Premium |

### Decision log
| Decision | Choice | Alternative kept open |
|---|---|---|
| Backend | Spring Boot for writes, money and integrations | Supabase Edge Functions only, if the team drops Java |
| Database, auth, realtime | Supabase | — |
| Schedules and background work | Supabase Cron + Queues | JobRunr inside Spring |
| Schema migrations | Supabase CLI migrations | Flyway |
| App reads | Supabase Data API under RLS for simple lists | All reads through Spring |
| File storage | Cloudflare R2 | Supabase Storage (would make the stack 100% Supabase apart from Spring) |
| Frontend | Flutter for website and Android | — |
| OTP and SMS | Twilio | Local Indian SMS provider for cheaper reminders |
| iOS | Not in scope | Same Flutter code; needs an Apple developer account and a Mac |

Supabase feature details (JWKS, token hook, Twilio Verify provider, Cron, Queues, Vault, Branching, pooler) and prices are from my knowledge, not checked against current documentation; confirm them during setup.