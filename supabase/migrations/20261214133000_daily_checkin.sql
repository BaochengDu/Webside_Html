begin;
set local lock_timeout='5s';

-- Retain all currently deployed ledger types, including independently shipped rewards.
do $$
declare rule text;
begin
 select pg_catalog.pg_get_expr(conbin, conrelid) into strict rule
 from pg_catalog.pg_constraint
 where conrelid='bowen_private.credit_events'::regclass
   and conname='credit_events_kind_check' and contype='c';
 alter table bowen_private.credit_events drop constraint credit_events_kind_check;
 execute 'alter table bowen_private.credit_events add constraint credit_events_kind_check check (('
   ||rule||') or kind=''daily_checkin'')';
end $$;

-- Install schema independently of rollout. Existing app versions and direct
-- RPC clients must not credit the live ledger until explicitly enabled.
create table bowen_private.daily_checkin_config(
 singleton boolean primary key default true check(singleton),
 enabled boolean not null default false
);
insert into bowen_private.daily_checkin_config default values;
alter table bowen_private.daily_checkin_config enable row level security;
revoke all on bowen_private.daily_checkin_config from public,anon,authenticated,service_role;

create table bowen_private.daily_checkins(
 user_id uuid not null references bowen_private.credit_accounts(user_id) on delete cascade,
 reward_day date not null,
 streak integer not null check(streak>0),
 base_cents integer not null check(base_cents=case when streak<7 then 5 else 100 end),
 bonus_cents integer not null check(bonus_cents=0 or (streak=30 and bonus_cents=1000)),
 primary key(user_id,reward_day)
);
create unique index daily_checkins_bonus_once on bowen_private.daily_checkins(user_id) where bonus_cents>0;
alter table bowen_private.daily_checkins enable row level security;
revoke all on bowen_private.daily_checkins from public,anon,authenticated,service_role;

-- The optional clock argument is ONLY for privileged regression tests. The public
-- RPC accepts no parameters and reads the server clock after taking the wallet lock.
create function bowen_private.daily_checkin_at(p_user uuid,p_time timestamptz default null)
returns jsonb language plpgsql set search_path='' as $$
declare d date; previous bowen_private.daily_checkins; next_streak int; base int; bonus int:=0;
 wallet_balance bigint;
begin
 if p_user is null or not exists(select 1 from auth.users u join public.profiles p on p.id=u.id
     where u.id=p_user and u.email_confirmed_at is not null and p.username is not null)
 then return '{"status":"login"}'; end if;
 select balance into wallet_balance from bowen_private.credit_accounts where user_id=p_user for update;
 if not found then return '{"status":"unavailable"}'; end if;
 d:=(coalesce(p_time,clock_timestamp()) at time zone 'Asia/Shanghai')::date;
 select * into previous from bowen_private.daily_checkins
 where user_id=p_user order by reward_day desc limit 1;
 if previous.reward_day=d then
   return jsonb_build_object('status','already_claimed','day',d,'streak',previous.streak,
      'award_cents',0,'balance_cents',wallet_balance);
 end if;
 -- Protect against a backwards-adjusted server clock.
 if previous.reward_day>d then return '{"status":"unavailable"}'; end if;
 next_streak:=case when previous.reward_day=d-1 then previous.streak+1 else 1 end;
 base:=case when next_streak<7 then 5 else 100 end;
 if next_streak=30 and not exists(select from bowen_private.daily_checkins
    where user_id=p_user and bonus_cents>0) then bonus:=1000;end if;
 begin
   update bowen_private.credit_accounts set balance=balance+base+bonus
   where user_id=p_user returning balance into wallet_balance;
   insert into bowen_private.daily_checkins values(p_user,d,next_streak,base,bonus);
   insert into bowen_private.credit_events(user_id,delta,kind,note,delta_quanta)
   values(p_user,base+bonus,'daily_checkin',
       case when bonus>0 then '每日签到 · 含首次连续 30 天奖励' else '每日签到' end,
       (base+bonus)::numeric*360000000000);
 exception when numeric_value_out_of_range then
   -- Precision trigger may reject a grant near the wallet limit. Roll back the
   -- complete award, including the receipt; a later legitimate use can retry.
   return '{"status":"limit"}';
 end;
 return jsonb_build_object('status','claimed','day',d,'streak',next_streak,'base_cents',base,
    'bonus_cents',bonus,'award_cents',base+bonus,'balance_cents',wallet_balance);
end $$;
revoke all on function bowen_private.daily_checkin_at(uuid,timestamptz) from public,anon,authenticated,service_role;

create function public.bowen_daily_checkin() returns jsonb
language sql security definer set search_path='' as $$
 select case
   when auth.uid() is null then '{"status":"login"}'::jsonb
   when coalesce((select enabled from bowen_private.daily_checkin_config where singleton),false)
     then bowen_private.daily_checkin_at(auth.uid())
   else '{"status":"disabled"}'::jsonb
 end
$$;
revoke all on function public.bowen_daily_checkin() from public,anon,authenticated,service_role;
grant execute on function public.bowen_daily_checkin() to authenticated;
commit;
