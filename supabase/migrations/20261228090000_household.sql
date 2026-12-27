-- 0035 (P1-OCC-10): who lives in the flat (a family or bachelors), and a family photo. The person who pays is the lease's occupant; the others are occupants of the same flat.
alter table public.leases add column household text check (household in ('FAMILY','BACHELORS'));   -- null = not asked (older leases)
alter table public.occupant_documents drop constraint occupant_documents_doc_type_check;
alter table public.occupant_documents add constraint occupant_documents_doc_type_check
  check (doc_type in ('AGREEMENT','ID_PROOF','POLICE_VERIFICATION','PHOTO','OTHER','AADHAAR','PAN','SIGNATURE','PASSPORT','FAMILY_PHOTO'));
