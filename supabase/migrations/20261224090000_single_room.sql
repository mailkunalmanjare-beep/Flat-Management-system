-- 0033 (P1-PROP-04): a flat can be a single room.
alter table public.flats drop constraint flats_type_check;
alter table public.flats add constraint flats_type_check check (type in ('ROOM','1RK','1BHK','2BHK','3BHK','4BHK','SHOP','OFFICE','OTHER'));
