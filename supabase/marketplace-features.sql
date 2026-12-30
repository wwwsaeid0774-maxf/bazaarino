-- Bazaarino: authentication, seller contact, private conversations and secure image uploads
-- Run once in Supabase SQL Editor. Never put the service_role key in the Android app.

alter table public.listings add column if not exists seller_id uuid references auth.users(id) on delete set null;
alter table public.listings add column if not exists seller_phone text;

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  listing_id text not null,
  buyer_id uuid not null references auth.users(id) on delete cascade,
  seller_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint conversations_distinct_people check (buyer_id <> seller_id),
  constraint conversations_unique_pair unique (listing_id, buyer_id, seller_id)
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 4000),
  created_at timestamptz not null default now()
);

create index if not exists conversations_buyer_updated_idx on public.conversations (buyer_id, updated_at desc);
create index if not exists conversations_seller_updated_idx on public.conversations (seller_id, updated_at desc);
create index if not exists messages_conversation_created_idx on public.messages (conversation_id, created_at);

alter table public.listings enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;

drop policy if exists "Authenticated users can create listings" on public.listings;
create policy "Authenticated users can create listings" on public.listings
for insert to authenticated
with check (seller_id = auth.uid() and status = 'pending');

drop policy if exists "Participants can read conversations" on public.conversations;
create policy "Participants can read conversations" on public.conversations
for select to authenticated
using (buyer_id = auth.uid() or seller_id = auth.uid());

drop policy if exists "Buyers can start conversations" on public.conversations;
create policy "Buyers can start conversations" on public.conversations
for insert to authenticated
with check (buyer_id = auth.uid() and seller_id <> auth.uid());

drop policy if exists "Participants can read messages" on public.messages;
create policy "Participants can read messages" on public.messages
for select to authenticated
using (exists (
  select 1 from public.conversations c
  where c.id = conversation_id and (c.buyer_id = auth.uid() or c.seller_id = auth.uid())
));

drop policy if exists "Participants can send messages" on public.messages;
create policy "Participants can send messages" on public.messages
for insert to authenticated
with check (
  sender_id = auth.uid()
  and exists (
    select 1 from public.conversations c
    where c.id = conversation_id and (c.buyer_id = auth.uid() or c.seller_id = auth.uid())
  )
);

-- Only signed-in users can upload images. Public read is needed for approved ad photos.
drop policy if exists "Public can upload ad images" on storage.objects;
drop policy if exists "Authenticated users can upload ad images" on storage.objects;
create policy "Authenticated users can upload ad images" on storage.objects
for insert to authenticated
with check (bucket_id = 'ad-images');

drop policy if exists "Public can view ad images" on storage.objects;
create policy "Public can view ad images" on storage.objects
for select to anon, authenticated
using (bucket_id = 'ad-images');
