-- 0032 (P1-VOICE-01): voice notes. The private bucket also takes short recordings (complaints and notices); a notice can be spoken.
update storage.buckets set allowed_mime_types = array['application/pdf', 'image/jpeg', 'image/png', 'audio/webm', 'audio/mp4', 'audio/ogg', 'audio/mpeg']
  where id = 'files';
alter table public.notices add column voice_key text;  -- Storage key notices/<org>/...; tenants of the notice's flats may play it
