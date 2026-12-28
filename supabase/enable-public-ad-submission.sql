-- بازارینو: فعال‌سازی ثبت آگهی از اپ اندروید و نمایش آگهی‌های تأییدشده
-- این فایل را فقط یک‌بار در Supabase > SQL Editor اجرا کنید.

create table if not exists public.listings (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  price numeric,
  category text,
  city text,
  status text not null default 'pending',
  created_at timestamptz not null default now()
);

alter table public.listings enable row level security;

-- تشخیص مدیر بدون ایجاد حلقه در سیاست‌های RLS
create or replace function public.is_bazaarino_admin()
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.admin_users
    where user_id = auth.uid()
  );
$$;

revoke all on function public.is_bazaarino_admin() from public;
grant execute on function public.is_bazaarino_admin() to authenticated;

grant usage on schema public to anon, authenticated;
grant insert on public.listings to anon, authenticated;
grant select, update, delete on public.listings to authenticated;

-- کاربران بدون ورود فقط می‌توانند آگهی در انتظار بررسی ثبت کنند.
drop policy if exists "Anyone can submit pending listings" on public.listings;
create policy "Anyone can submit pending listings"
on public.listings for insert
to anon, authenticated
with check (status = 'pending');

-- فقط مدیر می‌تواند فهرست کامل آگهی‌ها را ببیند و مدیریت کند.
drop policy if exists "Admins can manage all listings" on public.listings;
create policy "Admins can manage all listings"
on public.listings for all
to authenticated
using (public.is_bazaarino_admin())
with check (public.is_bazaarino_admin());

-- بازدیدکنندگان فقط آگهی‌های تأییدشده را می‌بینند.
grant select on public.listings to anon;
drop policy if exists "Public can view approved listings" on public.listings;
create policy "Public can view approved listings"
on public.listings for select
to anon, authenticated
using (status = 'approved');
