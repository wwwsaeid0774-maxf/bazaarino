-- Bazaarino nationwide locations
-- Run this once in Supabase SQL Editor before installing the updated Android build.
alter table public.listings
  add column if not exists province text;

create index if not exists listings_province_city_status_created_idx
  on public.listings (province, city, status, created_at desc);

comment on column public.listings.province is
  'Iran province name selected when the listing is submitted';
