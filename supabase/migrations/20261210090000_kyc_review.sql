-- ADR-036 / P2-RNT-04: the owner approves or rejects a tenant's whole KYC once (not per document).
-- NOT_SUBMITTED → SUBMITTED (profile saved + 4 KYC documents) → APPROVED | REJECTED (with a reason).
-- Any change by the tenant after a decision sends it back to SUBMITTED (or NOT_SUBMITTED when incomplete).
alter table public.occupants
  add column kyc_status text not null default 'NOT_SUBMITTED'
    constraint occupants_kyc_status_check check (kyc_status in ('NOT_SUBMITTED', 'SUBMITTED', 'APPROVED', 'REJECTED')),
  add column kyc_reviewed_at timestamptz,
  add column kyc_reviewed_by uuid references public.users (id),
  add column kyc_reject_reason text constraint occupants_kyc_reject_reason_check check (char_length(kyc_reject_reason) <= 300);

-- existing tenants whose profile and four documents are in: waiting for the owner
update public.occupants o set kyc_status = 'SUBMITTED'
where o.profile_submitted_at is not null and (
  select count(distinct d.doc_type) from public.occupant_documents d
  where d.occupant_id = o.id and d.deleted_at is null
    and d.doc_type in ('AADHAAR', 'PAN', 'PHOTO', 'SIGNATURE') and d.status <> 'REJECTED') = 4;

-- the admin "KYC to review" filter
create index occupants_kyc_review on public.occupants (org_id) where kyc_status = 'SUBMITTED';
