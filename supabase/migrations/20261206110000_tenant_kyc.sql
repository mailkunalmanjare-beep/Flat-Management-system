-- 0013 Tenant profile / KYC from the resident app (P2-RNT-04 extended): the tenant fills in their details
-- and uploads Aadhaar, PAN, photo and signature; the admin reviews them on the flat page.
-- Only the last 4 characters of an ID number are ever stored (same rule as occupants.id_proof_last4).

alter table public.occupant_documents drop constraint occupant_documents_doc_type_check;
alter table public.occupant_documents add constraint occupant_documents_doc_type_check
  check (doc_type in ('AGREEMENT','ID_PROOF','POLICE_VERIFICATION','PHOTO','OTHER','AADHAAR','PAN','SIGNATURE'));
alter table public.occupant_documents
  add column id_last4 text check (id_last4 ~ '^[0-9A-Z]{4}$');               -- Aadhaar / PAN: last 4 only

alter table public.occupants
  add column permanent_address text check (length(permanent_address) <= 500),
  add column occupation text check (length(occupation) <= 100),
  add column profile_submitted_at timestamptz;                               -- set when the tenant submits the profile
