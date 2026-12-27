-- 0035: family or bachelors on a lease; a family photo among the documents.
begin;
create extension if not exists pgtap with schema extensions;
select plan(3);
select col_is_null('public', 'leases', 'household', 'older leases do not say who lives there');
select col_has_check('public', 'leases', 'household', 'only FAMILY or BACHELORS');
select ok((select pg_get_constraintdef(oid) like '%FAMILY_PHOTO%' and pg_get_constraintdef(oid) like '%PASSPORT%' from pg_constraint where conname = 'occupant_documents_doc_type_check'), 'a family photo can be saved, and the older types too');
select * from finish();
rollback;
