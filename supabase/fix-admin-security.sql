-- اصلاح امن سیاست‌های مدیر بازارینو
-- این اسکریپت را در Supabase SQL Editor اجرا کنید.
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

drop policy if exists "Admins can read admin list" on public.admin_users;
create policy "Admins can read admin list"
on public.admin_users for select to authenticated
using (user_id = auth.uid() or public.is_bazaarino_admin());

drop policy if exists "Admins can manage all listings" on public.listings;
create policy "Admins can manage all listings"
on public.listings for all to authenticated
using (public.is_bazaarino_admin())
with check (public.is_bazaarino_admin());
