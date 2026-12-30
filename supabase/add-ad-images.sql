-- بازارینو: فعال‌سازی عکس آگهی
-- این اسکریپت را یک‌بار در Supabase > SQL Editor اجرا کنید.
alter table public.listings add column if not exists image_url text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('ad-images', 'ad-images', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = true, file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg','image/png','image/webp'];

drop policy if exists "Public can upload ad images" on storage.objects;
create policy "Public can upload ad images" on storage.objects
for insert to anon, authenticated
with check (bucket_id = 'ad-images');

drop policy if exists "Public can view ad images" on storage.objects;
create policy "Public can view ad images" on storage.objects
for select to anon, authenticated
using (bucket_id = 'ad-images');