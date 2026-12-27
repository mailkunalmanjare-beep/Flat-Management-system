-- 0034: the language of messages; only the three languages.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);
select col_default_is('public', 'org_settings', 'message_language', 'en', 'messages start in English');
select col_is_null('public', 'occupants', 'message_language', 'a tenant follows the organization until told otherwise');
select col_has_check('public', 'org_settings', 'message_language', 'only en, hi, mr');
select col_has_check('public', 'occupants', 'message_language', 'only en, hi, mr');
select * from finish();
rollback;
