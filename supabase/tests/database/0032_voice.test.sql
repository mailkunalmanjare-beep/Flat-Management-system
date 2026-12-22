-- 0032: the bucket takes recordings; a notice keeps its voice.
begin;
create extension if not exists pgtap with schema extensions;
select plan(2);
select ok((select 'audio/webm' = any(allowed_mime_types) from storage.buckets where id = 'files'), 'the bucket takes a recording');
select has_column('public', 'notices', 'voice_key', 'a notice can carry a voice');
select * from finish();
rollback;
