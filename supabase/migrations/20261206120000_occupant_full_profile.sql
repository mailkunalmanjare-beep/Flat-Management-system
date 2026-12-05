-- 0014 Full tenant form (P1-OCC-01 / P2-RNT-04 extended): passport document, date of birth, gender and
-- police verification details. Aadhaar auto-fill reads the card's QR code on the server (ADR-027).

alter table public.occupant_documents drop constraint occupant_documents_doc_type_check;
alter table public.occupant_documents add constraint occupant_documents_doc_type_check
  check (doc_type in ('AGREEMENT','ID_PROOF','POLICE_VERIFICATION','PHOTO','OTHER','AADHAAR','PAN','SIGNATURE','PASSPORT'));

alter table public.occupants
  add column date_of_birth date,
  add column gender text check (gender in ('M','F','T')),
  add column police_station text check (length(police_station) <= 120),
  add column police_verification_ref text check (length(police_verification_ref) <= 60),
  add column police_verification_status text not null default 'NOT_STARTED'
    check (police_verification_status in ('NOT_STARTED','APPLIED','VERIFIED','REJECTED')),
  add column police_verified_on date;
