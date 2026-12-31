-- Bazaarino: grant admin access to the verified account
-- Run this script in Supabase Dashboard > SQL Editor.
-- It does not change passwords or modify listings.
do $$
begin
  if not exists (
    select 1 from auth.users
    where id = 'dc34155b-6712-4833-bad1-f08deff80d16'::uuid
  ) then
    raise exception 'Admin account UUID was not found in auth.users. Verify the selected Supabase project and user UUID.';
  end if;

  create table if not exists public.admin_users (
    user_id uuid primary key references auth.users(id) on delete cascade,
    created_at timestamptz not null default now()
  );

  insert into public.admin_users (user_id)
  values ('dc34155b-6712-4833-bad1-f08deff80d16'::uuid)
  on conflict (user_id) do nothing;
end
$$;

-- Verify the account now has admin access:
select
  u.id as user_id,
  u.email,
  case when a.user_id is not null then 'ADMIN ACCESS ENABLED'
       else 'NOT ENABLED' end as admin_status
from auth.users u
left join public.admin_users a on a.user_id = u.id
where u.id = 'dc34155b-6712-4833-bad1-f08deff80d16'::uuid;
