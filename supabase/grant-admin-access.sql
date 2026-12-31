-- Bazaarino: activate admin access for the supplied account.
-- Run this complete script in the Supabase SQL Editor for project zodqhbufcpralbjkdmwu.

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

insert into public.admin_users (user_id)
select id
from auth.users
where id = 'dc34155b-6712-4833-bad1-f08deff80d16'::uuid
on conflict (user_id) do nothing;

alter table public.admin_users enable row level security;
grant select on public.admin_users to authenticated;
drop policy if exists "Admins can read admin list" on public.admin_users;
create policy "Admins can read admin list"
on public.admin_users for select to authenticated
using (user_id = auth.uid());

grant select, insert, update, delete on public.listings to authenticated;
drop policy if exists "Admins can manage all listings" on public.listings;
create policy "Admins can manage all listings"
on public.listings for all to authenticated
using (exists (select 1 from public.admin_users a where a.user_id = auth.uid()))
with check (exists (select 1 from public.admin_users a where a.user_id = auth.uid()));

select
  u.id as user_id,
  u.email,
  case when a.user_id is not null then 'ADMIN ACCESS ENABLED'
       else 'ACCOUNT NOT FOUND OR NOT ENABLED' end as admin_status
from auth.users u
left join public.admin_users a on a.user_id = u.id
where u.id = 'dc34155b-6712-4833-bad1-f08deff80d16'::uuid;
