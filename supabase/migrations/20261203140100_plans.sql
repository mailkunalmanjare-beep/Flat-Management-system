-- 0001b plans + feature flags (PRD §9). Reference data every environment needs, so it lives in a
-- migration, not seed.sql. Re-runnable: prices/limits are upserted; Super Admin edits them later (P1-OPS-03).

insert into public.plans (code, name, price_per_flat, max_flats, monthly_messages) values
  ('FREE',    'Free',     0, 25,   0),
  ('BASIC',   'Basic',    9, 150,  500),
  ('PRO',     'Pro',     19, null, 2000),
  ('PREMIUM', 'Premium', 29, null, 5000)
on conflict (code) do update
  set name = excluded.name, price_per_flat = excluded.price_per_flat,
      max_flats = excluded.max_flats, monthly_messages = excluded.monthly_messages;

-- Free = Phase 1 core only (no feature rows needed). Each plan lists every feature it unlocks.
insert into public.plan_features (plan_code, feature)
select p.code, f.feature
from (values
  ('BASIC', 1), ('PRO', 2), ('PREMIUM', 3)
) as p(code, tier)
join (values
  ('AUTO_INVOICE', 1), ('RAZORPAY_LINKS', 1), ('REMINDERS', 1), ('REPORTS', 1), ('RESIDENT_APP', 1),
  ('GUARD_APP', 2), ('SUB_ADMINS', 2), ('STAFF', 2), ('VENDORS', 2), ('PARKING', 2),
  ('METER_BILLING', 3), ('AUTOPAY', 3), ('ESIGN', 3), ('CHECKLISTS', 3), ('AMENITIES', 3)
) as f(feature, tier) on f.tier <= p.tier
on conflict do nothing;
