-- 0036: the relation of a family member.
begin;
create extension if not exists pgtap with schema extensions;
select plan(2);
select col_is_null('public', 'occupants', 'relation', 'people saved earlier have no relation');
select col_has_check('public', 'occupants', 'relation', 'only known relations');
select * from finish();
rollback;
