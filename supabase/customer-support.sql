-- Bazaarino public customer support (anonymous tickets)
create table if not exists public.support_tickets (
 id uuid primary key default gen_random_uuid(), access_token uuid not null unique default gen_random_uuid(),
 name text not null, contact text not null, subject text not null,
 status text not null default 'open' check(status in ('open','closed')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), last_message_at timestamptz not null default now()
);
create table if not exists public.support_messages (
 id uuid primary key default gen_random_uuid(), ticket_id uuid not null references public.support_tickets(id) on delete cascade,
 sender_role text not null check(sender_role in ('user','admin')), body text not null check(char_length(body) between 1 and 5000), created_at timestamptz not null default now()
);
create index if not exists support_tickets_last_message_idx on public.support_tickets(last_message_at desc);
create index if not exists support_messages_ticket_created_idx on public.support_messages(ticket_id,created_at);
alter table public.support_tickets enable row level security;
alter table public.support_messages enable row level security;
revoke all on public.support_tickets,public.support_messages from anon,authenticated;
drop policy if exists "No direct support ticket access" on public.support_tickets;
drop policy if exists "No direct support message access" on public.support_messages;

create or replace function public.support_open_ticket(p_name text,p_contact text,p_subject text,p_body text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare t public.support_tickets; b text:=btrim(coalesce(p_body,''));
begin
 if length(btrim(coalesce(p_name,''))) not between 2 and 100 then raise exception 'نام باید بین ۲ تا ۱۰۰ نویسه باشد'; end if;
 if length(btrim(coalesce(p_contact,''))) not between 3 and 150 then raise exception 'راه ارتباطی معتبر وارد کنید'; end if;
 if length(btrim(coalesce(p_subject,''))) not between 3 and 160 then raise exception 'موضوع باید بین ۳ تا ۱۶۰ نویسه باشد'; end if;
 if length(b) not between 1 and 5000 then raise exception 'متن پیام الزامی است و حداکثر ۵۰۰۰ نویسه دارد'; end if;
 insert into public.support_tickets(name,contact,subject) values(btrim(p_name),btrim(p_contact),btrim(p_subject)) returning * into t;
 insert into public.support_messages(ticket_id,sender_role,body) values(t.id,'user',b);
 return jsonb_build_object('ticket_id',t.id,'access_token',t.access_token,'status',t.status);
end; $$;

create or replace function public.support_get_ticket(p_access_token text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare t public.support_tickets;
begin
 select * into t from public.support_tickets where access_token::text=p_access_token;
 if not found then raise exception 'درخواست پشتیبانی پیدا نشد'; end if;
 return jsonb_build_object('ticket',jsonb_build_object('id',t.id,'name',t.name,'contact',t.contact,'subject',t.subject,'status',t.status,'created_at',t.created_at,'last_message_at',t.last_message_at),
 'messages',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'sender_role',m.sender_role,'body',m.body,'created_at',m.created_at) order by m.created_at) from public.support_messages m where m.ticket_id=t.id),'[]'::jsonb));
end; $$;

create or replace function public.support_send_message(p_access_token text,p_body text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare t public.support_tickets; m public.support_messages; b text:=btrim(coalesce(p_body,''));
begin
 if length(b) not between 1 and 5000 then raise exception 'متن پیام الزامی است و حداکثر ۵۰۰۰ نویسه دارد'; end if;
 select * into t from public.support_tickets where access_token::text=p_access_token for update;
 if not found then raise exception 'درخواست پشتیبانی پیدا نشد'; end if;
 if t.status<>'open' then raise exception 'این درخواست بسته شده است'; end if;
 insert into public.support_messages(ticket_id,sender_role,body) values(t.id,'user',b) returning * into m;
 update public.support_tickets set updated_at=now(),last_message_at=now() where id=t.id;
 return jsonb_build_object('id',m.id,'sender_role',m.sender_role,'body',m.body,'created_at',m.created_at);
end; $$;

create or replace function public.support_admin_list()
returns table(id uuid,name text,contact text,subject text,status text,created_at timestamptz,last_message_at timestamptz)
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) then raise exception 'دسترسی مدیر لازم است'; end if;
 return query select t.id,t.name,t.contact,t.subject,t.status,t.created_at,t.last_message_at from public.support_tickets t order by t.last_message_at desc limit 300;
end; $$;

create or replace function public.support_admin_get(p_ticket_id uuid)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare t public.support_tickets;
begin
 if not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) then raise exception 'دسترسی مدیر لازم است'; end if;
 select * into t from public.support_tickets where id=p_ticket_id;
 if not found then raise exception 'درخواست پیدا نشد'; end if;
 return jsonb_build_object('ticket',to_jsonb(t)-'access_token','messages',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'sender_role',m.sender_role,'body',m.body,'created_at',m.created_at) order by m.created_at) from public.support_messages m where m.ticket_id=t.id),'[]'::jsonb));
end; $$;

create or replace function public.support_admin_reply(p_ticket_id uuid,p_body text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare m public.support_messages; b text:=btrim(coalesce(p_body,''));
begin
 if not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) then raise exception 'دسترسی مدیر لازم است'; end if;
 if length(b) not between 1 and 5000 then raise exception 'متن پاسخ الزامی است'; end if;
 if not exists(select 1 from public.support_tickets where id=p_ticket_id and status='open') then raise exception 'درخواست بسته است یا وجود ندارد'; end if;
 insert into public.support_messages(ticket_id,sender_role,body) values(p_ticket_id,'admin',b) returning * into m;
 update public.support_tickets set updated_at=now(),last_message_at=now() where id=p_ticket_id;
 return to_jsonb(m);
end; $$;

create or replace function public.support_admin_close(p_ticket_id uuid)
returns boolean language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) then raise exception 'دسترسی مدیر لازم است'; end if;
 update public.support_tickets set status='closed',updated_at=now(),last_message_at=now() where id=p_ticket_id;
 return found;
end; $$;

revoke all on function public.support_open_ticket(text,text,text,text) from public;
revoke all on function public.support_get_ticket(text) from public;
revoke all on function public.support_send_message(text,text) from public;
revoke all on function public.support_admin_list() from public;
revoke all on function public.support_admin_get(uuid) from public;
revoke all on function public.support_admin_reply(uuid,text) from public;
revoke all on function public.support_admin_close(uuid) from public;
grant execute on function public.support_open_ticket(text,text,text,text) to anon,authenticated;
grant execute on function public.support_get_ticket(text) to anon,authenticated;
grant execute on function public.support_send_message(text,text) to anon,authenticated;
grant execute on function public.support_admin_list() to authenticated;
grant execute on function public.support_admin_get(uuid) to authenticated;
grant execute on function public.support_admin_reply(uuid,text) to authenticated;
grant execute on function public.support_admin_close(uuid) to authenticated;
