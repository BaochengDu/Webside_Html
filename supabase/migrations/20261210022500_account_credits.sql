begin;

alter table public.profiles drop constraint profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('user','admin','owner'));
create unique index bowen_single_owner on public.profiles(role) where role='owner';
create or replace function bowen_private.is_admin() returns boolean
language sql stable security definer set search_path=''
as $$select exists(select 1 from public.profiles where id=auth.uid() and role in ('owner','admin'))$$;

create table bowen_private.credit_accounts (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  balance bigint not null default 0 check (balance between 0 and 1000000000000)
);
create table bowen_private.credit_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references bowen_private.credit_accounts(user_id) on delete cascade,
  delta bigint not null,
  kind text not null check(kind in ('welcome','owner_set','cloud_asr','cloud_translation','refund')),
  actor uuid,
  note text,
  created_at timestamptz not null default now()
);
create index bowen_credit_history on bowen_private.credit_events(user_id,created_at desc);
create table bowen_private.credit_jobs (
  user_id uuid not null references bowen_private.credit_accounts(user_id) on delete cascade,
  request_id uuid not null,
  kind text not null check(kind in ('cloud_asr','cloud_translation')),
  cost bigint not null check(cost between 1 and 100000000),
  status text not null default 'pending' check(status in ('pending','paid','refunded')),
  created_at timestamptz not null default now(),
  primary key(user_id,request_id)
);
-- Count attempted provider work, even if the user is refunded. Serializes provider budget across server instances.
create table bowen_private.credit_daily_usage (
  day date not null,
  kind text not null check (kind in ('cloud_asr','cloud_translation')),
  total bigint not null default 0 check(total>=0),
  primary key(day,kind)
);
alter table bowen_private.credit_daily_usage enable row level security;
revoke all on bowen_private.credit_daily_usage from public,anon,authenticated;

alter table bowen_private.credit_accounts enable row level security;
alter table bowen_private.credit_events enable row level security;
alter table bowen_private.credit_jobs enable row level security;
revoke all on bowen_private.credit_accounts,bowen_private.credit_events,bowen_private.credit_jobs from public,anon,authenticated;

create function bowen_private.grant_verified_welcome(p_uid uuid,p_registered timestamptz)
returns void language plpgsql security definer set search_path='' as $$
begin
  insert into bowen_private.credit_accounts values(p_uid,10000) on conflict do nothing;
  if not found then return; end if;
  insert into bowen_private.credit_events(user_id,delta,kind)
    values(p_uid,10000,'welcome');
  if p_registered < timestamptz '2027-07-01 00:00:00+08' then
    insert into public.memberships(user_id,active_from,expires_at)
    values(p_uid,now(),'infinity') on conflict(user_id) do nothing;
  end if;
end
$$;
revoke all on function bowen_private.grant_verified_welcome(uuid,timestamptz) from public,anon,authenticated;

create function bowen_private.grant_after_auth_confirm() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if new.email_confirmed_at is not null then
    perform bowen_private.grant_verified_welcome(new.id,new.created_at);
  end if;
  return new;
end
$$;
revoke all on function bowen_private.grant_after_auth_confirm() from public,anon,authenticated;
-- Initial profile trigger runs first (Postgres orders same-event triggers by name).
create trigger bowen_welcome_credit after insert or update of email_confirmed_at on auth.users
for each row execute function bowen_private.grant_after_auth_confirm();

create function public.bowen_account() returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
   'username',p.username,'nickname',p.nickname,'role',p.role,
   'balance_cents',coalesce(a.balance,0),
   'member',bowen_private.is_member(),
   'permanent_member',coalesce(m.expires_at='infinity' and bowen_private.is_member(),false),
   'history',coalesce((select jsonb_agg(to_jsonb(h) order by h.created_at desc)
    from (select delta,kind,created_at from bowen_private.credit_events
      where user_id=p.id order by created_at desc,id desc limit 25) h),'[]'::jsonb)
 ) from public.profiles p left join bowen_private.credit_accounts a on a.user_id=p.id
 left join public.memberships m on m.user_id=p.id where p.id=auth.uid()
$$;

create function public.bowen_staff_accounts(p_search text default '') returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare caller_role text;
begin
 select role into caller_role from public.profiles where id=auth.uid();
 if coalesce(caller_role,'user') not in ('admin','owner') then
   raise insufficient_privilege using message='staff access only';
 end if;
 return coalesce((select jsonb_agg(to_jsonb(r)) from (
   select p.id,p.username,p.nickname,p.role,
          case when caller_role='owner' then a.balance end as balance_cents
   from public.profiles p left join bowen_private.credit_accounts a on a.user_id=p.id
   where (p.username ilike '%'||left(coalesce(p_search,''),40)||'%'
     or p.nickname ilike '%'||left(coalesce(p_search,''),40)||'%'
     or p.id::text=coalesce(p_search,''))
     and (caller_role='owner' or p.role='user')
   order by p.created_at desc,p.id limit 40
 ) r),'[]'::jsonb);
end
$$;

create function public.bowen_owner_set_role(p_user uuid,p_role text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role='owner') then
   raise insufficient_privilege using message='owner access only';
 end if;
 if p_role is null or p_role not in ('admin','user') then raise exception 'invalid role'; end if;
 update public.profiles set role=p_role where id=p_user and role<>'owner';
 if not found then raise exception 'account not editable'; end if;
end
$$;

create function public.bowen_owner_set_balance(p_user uuid,p_balance bigint,p_reason text) returns bigint
language plpgsql security definer set search_path='' as $$
declare prior bigint;
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role='owner') then
   raise insufficient_privilege using message='owner access only';
 end if;
 if p_balance is null or p_balance not between 0 and 1000000000000
   or coalesce(char_length(btrim(p_reason)),0) not between 1 and 120 then
   raise exception 'invalid balance or reason';
 end if;
 select balance into prior from bowen_private.credit_accounts where user_id=p_user for update;
 if not found then raise exception 'account not verified'; end if;
 update bowen_private.credit_accounts set balance=p_balance where user_id=p_user;
 insert into bowen_private.credit_events(user_id,delta,kind,actor,note)
 values(p_user,p_balance-prior,'owner_set',auth.uid(),btrim(p_reason));
 return p_balance;
end
$$;

create function public.bowen_reserve_credit(p_user uuid,p_request uuid,p_kind text,p_cost bigint) returns text
language plpgsql security definer set search_path='' as $$
declare prior bigint; existing bowen_private.credit_jobs%rowtype;
  local_day date := (now() at time zone 'Asia/Shanghai')::date;
begin
 if p_kind is null or p_kind not in ('cloud_asr','cloud_translation') or p_cost is null or p_cost not between 1 and 100000000 then raise exception 'invalid charge'; end if;
 select balance into prior from bowen_private.credit_accounts where user_id=p_user for update;
 if not found then return 'unverified'; end if;
 select * into existing from bowen_private.credit_jobs where user_id=p_user and request_id=p_request;
 if found then return 'duplicate'; end if;
 if prior<p_cost then return 'insufficient'; end if;
 insert into bowen_private.credit_daily_usage(day,kind,total) values(local_day,p_kind,0) on conflict do nothing;
 update bowen_private.credit_daily_usage set total=total+p_cost
 where day=local_day and kind=p_kind and total+p_cost<=1000;
 if not found then return 'daily_limit'; end if;
 insert into bowen_private.credit_jobs(user_id,request_id,kind,cost) values(p_user,p_request,p_kind,p_cost);
 update bowen_private.credit_accounts set balance=prior-p_cost where user_id=p_user;
 insert into bowen_private.credit_events(user_id,delta,kind,note) values(p_user,-p_cost,p_kind,p_request::text);
 return 'reserved';
end
$$;

create function public.bowen_finish_credit(p_user uuid,p_request uuid,p_success boolean) returns text
language plpgsql security definer set search_path='' as $$
declare j bowen_private.credit_jobs%rowtype;
begin
 if p_success is null then raise exception 'invalid outcome'; end if;
 perform 1 from bowen_private.credit_accounts where user_id=p_user for update;
 select * into j from bowen_private.credit_jobs where user_id=p_user and request_id=p_request for update;
 if not found then return 'not_found'; end if;
 if j.status<>'pending' then return j.status; end if;
 if p_success then
   update bowen_private.credit_jobs set status='paid' where user_id=p_user and request_id=p_request;
   return 'paid';
 end if;
 update bowen_private.credit_accounts set balance=balance+j.cost where user_id=p_user;
 insert into bowen_private.credit_events(user_id,delta,kind,note) values(p_user,j.cost,'refund',p_request::text);
 update bowen_private.credit_jobs set status='refunded' where user_id=p_user and request_id=p_request;
 return 'refunded';
end
$$;

revoke all on function public.bowen_account(),public.bowen_staff_accounts(text),
public.bowen_owner_set_role(uuid,text),public.bowen_owner_set_balance(uuid,bigint,text),
public.bowen_reserve_credit(uuid,uuid,text,bigint),public.bowen_finish_credit(uuid,uuid,boolean)
from public,anon,authenticated,service_role;
grant execute on function public.bowen_account(),public.bowen_staff_accounts(text),
public.bowen_owner_set_role(uuid,text),public.bowen_owner_set_balance(uuid,bigint,text) to authenticated;
grant execute on function public.bowen_reserve_credit(uuid,uuid,text,bigint),
public.bowen_finish_credit(uuid,uuid,boolean) to service_role;

-- Backfill only verified users; the grant is applied only once per account.
select bowen_private.grant_verified_welcome(id,created_at) from auth.users where email_confirmed_at is not null;
commit;
