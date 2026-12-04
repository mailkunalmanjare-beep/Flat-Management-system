-- 0008 Supabase Storage replaces Cloudflare R2 (ADR-024).
-- One private bucket. No storage.objects policies for app users: apps upload and download only through
-- short-lived signed URLs that Spring issues with the secret key (rule 8), so a direct API call sees nothing.
-- Bucket limits are the hard stop on real uploads: 10 MB, PDF/JPG/PNG only (Spring also checks 5 MB for images).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('files', 'files', false, 10485760, array['application/pdf', 'image/jpeg', 'image/png'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;
