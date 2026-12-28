-- بازارینو: دسترسی امن مدیر پنل وب
-- ابتدا یک کاربر مدیر را در Supabase Authentication > Users بسازید.
-- سپس UUID همان کاربر را در دستور INSERT پایین جایگزین کنید و SQL را اجرا کنید.

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.admin_users enable row level security;
alter table public.listings enable row level security;

drop policy if exists "Admins can read admin list" on public.admin_users;
create policy "Admins can read admin list"
on public.admin_users for select to authenticated
using (user_id = auth.uid());

drop policy if exists "Admins can manage all listings" on public.listings;
create policy "Admins can manage all listings"
on public.listings for all to authenticated
using (exists (select 1 from public.admin_users a where a.user_id = auth.uid()))
with check (exists (select 1 from public.admin_users a where a.user_id = auth.uid()));

-- نمونه؛ UUID واقعی حساب مدیر را جایگزین کنید:
-- insert into public.admin_users (user_id) values ('00000000-0000-0000-0000-000000000000');
