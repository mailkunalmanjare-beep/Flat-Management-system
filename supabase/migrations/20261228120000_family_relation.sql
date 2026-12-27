-- 0036 (P1-OCC-11): how a family member (occupants.kind = FAMILY) is related to the main person of the flat.
alter table public.occupants add column relation text check (relation in ('WIFE','HUSBAND','SON','DAUGHTER','FATHER','MOTHER','BROTHER','SISTER','GRANDFATHER','GRANDMOTHER','FATHER_IN_LAW','MOTHER_IN_LAW','SON_IN_LAW','DAUGHTER_IN_LAW','OTHER'));   -- null = not asked
