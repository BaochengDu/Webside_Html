begin;
set local lock_timeout='5s';
set local statement_timeout='45s';

-- Keep other Wallet event kinds from the installed schema intact.
do $$
declare existing text;
begin
 select pg_get_expr(c.conbin,c.conrelid) into strict existing
 from pg_constraint c where c.conrelid='bowen_private.credit_events'::regclass
 and c.conname='credit_events_kind_check' and c.contype='c';
 alter table bowen_private.credit_events drop constraint credit_events_kind_check;
 execute 'alter table bowen_private.credit_events add constraint credit_events_kind_check check (('
   ||existing||') or kind=''calendar_sync'')';
end $$;

create table bowen_private.calendar_cloud_config(
 singleton boolean primary key default true check(singleton),
 enabled boolean not null default false,
 renewal_enabled boolean not null default false,
 reminders_enabled boolean not null default false
);
insert into bowen_private.calendar_cloud_config default values;
create table bowen_private.calendar_cloud(
 user_id uuid primary key references public.profiles(id) on delete cascade,
 expires_at timestamptz not null,
 auto_renew boolean not null default false,
 renewal_failed boolean not null default false,
 remind_expiry boolean not null default false,
 snoozed_period timestamptz,
 rev integer not null default 0 check(rev>=0),
 data jsonb not null default '{"notes":[],"templates":[]}'::jsonb
);
create table bowen_private.calendar_sync_requests(
 user_id uuid not null references public.profiles(id) on delete cascade,
 request_id uuid not null,
 expires_at timestamptz not null,
 charged boolean not null,
 primary key(user_id,request_id)
);
alter table bowen_private.calendar_cloud_config enable row level security;
create table bowen_private.calendar_expiry_notices(
 user_id uuid not null references public.profiles(id) on delete cascade,
 period_end timestamptz not null,
 days_left smallint not null check(days_left between 0 and 3),
 primary key(user_id,period_end,days_left)
);
alter table bowen_private.calendar_expiry_notices enable row level security;
revoke all on bowen_private.calendar_expiry_notices from public,anon,authenticated,service_role;
create index calendar_expiry_reminders_due on bowen_private.calendar_cloud(expires_at,user_id) where remind_expiry;
create index calendar_cloud_due_idx on bowen_private.calendar_cloud(expires_at,user_id) where auto_renew;
alter table bowen_private.calendar_cloud enable row level security;
alter table bowen_private.calendar_sync_requests enable row level security;
revoke all on bowen_private.calendar_cloud_config,bowen_private.calendar_cloud,
 bowen_private.calendar_sync_requests from public,anon,authenticated,service_role;

create function bowen_private.calendar_data_valid(d jsonb)
returns boolean language plpgsql immutable set search_path='' as $$
declare k text; item jsonb; key_count int; id_list text[]; ident text; t text; day text;
begin
 if jsonb_typeof(d) is distinct from 'object' or octet_length(d::text)>450000 then return false; end if;
 select count(*) into key_count from jsonb_object_keys(d);
 if key_count<>2 or jsonb_typeof(d->'notes') is distinct from 'array' or jsonb_typeof(d->'templates') is distinct from 'array' then return false; end if;
 if jsonb_array_length(d->'notes')>2200 or jsonb_array_length(d->'templates')>60 then return false; end if;
 foreach k in array array['notes','templates'] loop
   id_list:='{}'::text[];
   for item in select value from jsonb_array_elements(d->k) loop
     if jsonb_typeof(item) is distinct from 'object' then return false; end if;
     select count(*) into key_count from jsonb_object_keys(item);
     if key_count<>(case when k='notes' then 6 else 5 end) then return false; end if;
     if jsonb_typeof(item->'id') is distinct from 'string' or jsonb_typeof(item->'title') is distinct from 'string'
       or jsonb_typeof(item->'body') is distinct from 'string' or jsonb_typeof(item->'time') is distinct from 'string'
       or jsonb_typeof(item->'remind') is distinct from 'boolean' then return false;
     end if;
     ident:=item->>'id'; t:=item->>'time';
     if ident !~ '^[A-Za-z0-9_-]{1,80}$' or ident=any(id_list) or char_length(btrim(item->>'title')) not between 1 and 80
        or char_length(item->>'body')>1200 or (t<>'' and t!~'^(0[0-9]|1[0-9]|2[0-3]):[0-5][0-9]$')
        or ((item->>'remind')::boolean and t='') then return false; end if;
     id_list:=array_append(id_list,ident);
     if k='notes' then
       day:=item->>'date';
       if jsonb_typeof(item->'date') is distinct from 'string' or day !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
         or day::date not between date '1900-01-01' and date '2199-12-31' then return false; end if;
     end if;
   end loop;
 end loop;
 return true;
exception when invalid_datetime_format or datetime_field_overflow or invalid_text_representation then return false;
end $$;
revoke all on function bowen_private.calendar_data_valid(jsonb) from public,anon,authenticated,service_role;

create function public.bowen_calendar_cloud(p_actor uuid,op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=p_actor; st bowen_private.calendar_cloud; receipt bowen_private.calendar_sync_requests;
 moment timestamptz:=clock_timestamp(); bal bigint; req uuid; expected int; changed bool; expiration timestamptz;
 snapshot jsonb; choice boolean; price constant bigint:=100;
begin
 if actor is null or not exists(select from auth.users u join public.profiles pr on pr.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and pr.username is not null)
 then return '{"status":"login"}'; end if;
 if not exists(select from bowen_private.calendar_cloud_config c where c.enabled) then return '{"status":"disabled"}'; end if;
 if op is null or jsonb_typeof(p) is distinct from 'object' then return '{"status":"invalid"}'; end if;
 if op in ('status','get') then
   if p<>'{}'::jsonb then return '{"status":"invalid"}'; end if;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor;
   return jsonb_build_object('status','ok','active',coalesce(st.expires_at>moment,false),'expires_at',st.expires_at,
       'rev',coalesce(st.rev,0),'auto_renew',coalesce(st.auto_renew,false),
       'renewal_failed',coalesce(st.renewal_failed,false),
       'remind_expiry',coalesce(st.remind_expiry,false),'snoozed',coalesce(st.snoozed_period=st.expires_at,false)) ||
     case when op='get' and st.expires_at>moment then jsonb_build_object('data',st.data) else '{}'::jsonb end;
 end if;
 if op='reminders' then
   if (select count(*) from jsonb_object_keys(p))<>1 or jsonb_typeof(p->'remind_expiry') is distinct from 'boolean'
      then return '{"status":"invalid"}'; end if;
   choice:=(p->>'remind_expiry')::boolean;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   if not found or st.expires_at<=clock_timestamp() then return '{"status":"inactive"}'; end if;
   update bowen_private.calendar_cloud a set remind_expiry=choice,
     snoozed_period=case when choice then null else a.snoozed_period end
     where a.user_id=actor returning * into st;
   return jsonb_build_object('status','ok','active',true,'expires_at',st.expires_at,'rev',st.rev,
        'auto_renew',st.auto_renew,'remind_expiry',st.remind_expiry,'snoozed',coalesce(st.snoozed_period=st.expires_at,false));
 end if;
 if op='snooze_reminders' then
   if p<>'{}'::jsonb then return '{"status":"invalid"}'; end if;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   if not found or not st.remind_expiry or not exists(select from bowen_private.calendar_expiry_notices n
      where n.user_id=actor and n.period_end=st.expires_at)
   then return '{"status":"no_period"}'; end if;
   update bowen_private.calendar_cloud a set snoozed_period=a.expires_at where a.user_id=actor;
   return '{"status":"ok"}';
 end if;
 if op='renewal' then
   if (select count(*) from jsonb_object_keys(p))<>1 or jsonb_typeof(p->'auto_renew') is distinct from 'boolean'
   then return '{"status":"invalid"}'; end if;
   choice:=(p->>'auto_renew')::boolean;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   if not found or (choice and st.expires_at<=clock_timestamp()) then return '{"status":"inactive"}'; end if;
   update bowen_private.calendar_cloud a set auto_renew=choice,renewal_failed=false
     where a.user_id=actor returning * into st;
   return jsonb_build_object('status','ok','active',st.expires_at>clock_timestamp(),'expires_at',st.expires_at,
       'rev',st.rev,'auto_renew',st.auto_renew,'renewal_failed',st.renewal_failed,
       'remind_expiry',st.remind_expiry,'snoozed',coalesce(st.snoozed_period=st.expires_at,false));
 end if;
 if op='activate' then
   if (select count(*) from jsonb_object_keys(p))<>5 or jsonb_typeof(p->'remind_expiry') is distinct from 'boolean'
     or jsonb_typeof(p->'auto_renew') is distinct from 'boolean'
     or not bowen_private.calendar_data_valid(p->'data') or p->'accepted' is distinct from 'true'::jsonb
     or coalesce(p->>'request','') !~ '^[0-9a-fA-F-]{36}$' then return '{"status":"invalid"}'; end if;
   req:=(p->>'request')::uuid;
   choice:=(p->>'auto_renew')::boolean;
   select a.balance into bal from bowen_private.credit_accounts a where a.user_id=actor for update;
   if not found then return '{"status":"insufficient"}'; end if;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   select * into receipt from bowen_private.calendar_sync_requests r where r.user_id=actor and r.request_id=req;
   moment:=clock_timestamp();
   if found then
     return jsonb_build_object('status','ok','active',coalesce(st.expires_at>moment,false),'expires_at',st.expires_at,
       'rev',coalesce(st.rev,0),'charged',receipt.charged,'backed_up',receipt.charged,'auto_renew',coalesce(st.auto_renew,false),'remind_expiry',coalesce(st.remind_expiry,false),'snoozed',coalesce(st.snoozed_period=st.expires_at,false),'replayed',true,'balance_cents',bal);
   end if;
   changed:=not coalesce(st.expires_at>moment,false);
   if changed then
     if bal<price then return jsonb_build_object('status','insufficient','balance_cents',bal); end if;
     -- Keep previously backed-up items not present on this device. Match on stable IDs.
     select jsonb_object_agg(k,(p->'data'->k)||coalesce((
          select jsonb_agg(old.entry order by old.ord)
          from jsonb_array_elements(st.data->k) with ordinality as old(entry,ord)
          where not exists(select from jsonb_array_elements(p->'data'->k) local(entry)
                           where local.entry->>'id'=old.entry->>'id')
       ),'[]'::jsonb)) into snapshot from unnest(array['notes','templates']) k;
     if not bowen_private.calendar_data_valid(snapshot) then return '{"status":"capacity"}'; end if;
     -- One calendar month anchored to the site time zone.
     expiration:=(moment at time zone 'Asia/Shanghai' + interval '1 month') at time zone 'Asia/Shanghai';
     update bowen_private.credit_accounts a set balance=a.balance-price where a.user_id=actor returning a.balance into bal;
     insert into bowen_private.credit_events(user_id,delta,kind,note)
       values(actor,-price,'calendar_sync','日历备忘云同步 · 一个月');
     insert into bowen_private.calendar_cloud(user_id,expires_at,auto_renew,remind_expiry,rev,data)
       values(actor,expiration,choice,(p->>'remind_expiry')::boolean,1,snapshot)
       on conflict(user_id) do update set expires_at=excluded.expires_at,auto_renew=excluded.auto_renew,
          renewal_failed=false,remind_expiry=excluded.remind_expiry,snoozed_period=null,rev=calendar_cloud.rev+1,data=excluded.data returning * into st;
   end if;
   insert into bowen_private.calendar_sync_requests values(actor,req,st.expires_at,changed);
   return jsonb_build_object('status','ok','active',true,'expires_at',st.expires_at,'rev',st.rev,
     'charged',changed,'backed_up',changed,'auto_renew',st.auto_renew,'renewal_failed',st.renewal_failed,'remind_expiry',st.remind_expiry,
     'snoozed',coalesce(st.snoozed_period=st.expires_at,false),'replayed',false,'balance_cents',bal);
 end if;
 if op='put' then
   if (select count(*) from jsonb_object_keys(p))<>2 or jsonb_typeof(p->'rev') is distinct from 'number'
      or (p->>'rev') !~ '^[0-9]{1,10}$' then return '{"status":"invalid"}'; end if;
   expected:=(p->>'rev')::int;
   if not bowen_private.calendar_data_valid(p->'data') then return '{"status":"invalid"}'; end if;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   if st.expires_at is null or st.expires_at<=clock_timestamp() then return '{"status":"inactive"}'; end if;
   if st.rev<>expected then return jsonb_build_object('status','conflict','rev',st.rev); end if;
   if st.data is distinct from p->'data' then
     update bowen_private.calendar_cloud a set rev=a.rev+1,data=p->'data' where a.user_id=actor returning * into st;
   end if;
   return jsonb_build_object('status','ok','active',true,'expires_at',st.expires_at,'rev',st.rev);
 end if;
 return '{"status":"invalid"}';
exception when invalid_text_representation or numeric_value_out_of_range then return '{"status":"invalid"}';
end $$;
revoke all on function public.bowen_calendar_cloud(uuid,text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_calendar_cloud(uuid,text,jsonb) to service_role;
-- Schedule into the signed-in user's existing AI customer service thread. No model call,
-- memo contents, public contact or off-site notification is needed.
create function bowen_private.calendar_send_expiry_notices(moment timestamptz default clock_timestamp())
returns integer language plpgsql security definer set search_path='' as $$
declare due record; st bowen_private.calendar_cloud; local_time timestamp:=moment at time zone 'Asia/Shanghai';
 day_start date:=local_time::date; local_expiry timestamp; left_days integer; message text; n integer:=0;
begin
 if not exists(select from bowen_private.calendar_cloud_config where enabled and reminders_enabled) then return 0; end if;
 for due in select c.user_id from bowen_private.calendar_cloud c where c.remind_expiry
      and c.snoozed_period is distinct from c.expires_at
      and c.expires_at >= (day_start::timestamp at time zone 'Asia/Shanghai')
      and c.expires_at < ((day_start+4)::timestamp at time zone 'Asia/Shanghai')
      and (local_time::time >= time '09:00' or (c.expires_at at time zone 'Asia/Shanghai')::date=day_start)
      and not exists(select from bowen_private.calendar_expiry_notices d where d.user_id=c.user_id
          and d.period_end=c.expires_at and d.days_left=(c.expires_at at time zone 'Asia/Shanghai')::date-day_start)
      and exists(select from auth.users u join public.profiles pr on pr.id=u.id
           where u.id=c.user_id and u.email_confirmed_at is not null and pr.username is not null)
      order by c.expires_at,c.user_id limit 150 loop
   select * into st from bowen_private.calendar_cloud where user_id=due.user_id for update skip locked;
   if not found or not st.remind_expiry or st.snoozed_period=st.expires_at then continue; end if;
   local_expiry:=st.expires_at at time zone 'Asia/Shanghai';
   left_days:=local_expiry::date-day_start;
   if left_days not between 0 and 3 or (left_days>0 and local_time::time<time '09:00') then continue; end if;
   insert into bowen_private.calendar_expiry_notices values(st.user_id,st.expires_at,left_days)
       on conflict do nothing;
   if not found then continue; end if;
   message:='【日历云端备份】本期'||case when st.expires_at<=moment then '已于 ' else '将于 ' end
       ||to_char(local_expiry,'YYYY-MM-DD HH24:MI')||'（北京时间）到期'
       ||case when left_days>0 then '，还有 '||left_days||' 天。' else '。' end
       ||case when st.auto_renew then '自动续费：已开启。到期时余额足够才扣 1 潼币续一个月。'
              else '自动续费：已关闭，到期不会扣费。' end
       ||' 回复「不再提醒」可跳过本期剩余提醒，不影响自动续费。';
   insert into bowen_private.ai_chat_history(owner_id,peer,id,body,mine)
       values(st.user_id,'help',gen_random_uuid(),message,false);
   n:=n+1;
 end loop;
 -- Receipt-like dedup rows are only needed while the relevant period is current or recent.
 delete from bowen_private.calendar_expiry_notices where period_end < moment-interval '60 days';
 return n;
end $$;
revoke all on function bowen_private.calendar_send_expiry_notices(timestamptz) from public,anon,authenticated,service_role;

-- Cron only; never exposed via HTTP. Wallet then calendar locks match activation.
create function bowen_private.calendar_renew_due()
returns integer language plpgsql security definer set search_path='' as $$
declare due record; st bowen_private.calendar_cloud; bal bigint; moment timestamptz; renewed int:=0;
begin
 if not exists(select from bowen_private.calendar_cloud_config where enabled and renewal_enabled) then return 0; end if;
 for due in select user_id from bowen_private.calendar_cloud where auto_renew and expires_at<=clock_timestamp()
            order by expires_at,user_id limit 100 loop
   select balance into bal from bowen_private.credit_accounts where user_id=due.user_id for update skip locked;
   if not found then continue; end if;
   select * into st from bowen_private.calendar_cloud where user_id=due.user_id for update;
   moment:=clock_timestamp();
   if not found or not st.auto_renew or st.expires_at>moment then continue; end if;
   -- Give the separate reminder job a chance to post the expiry-day message before renewing.
   if st.remind_expiry and st.snoozed_period is distinct from st.expires_at
      and moment-st.expires_at < interval '5 minutes'
      and exists(select from bowen_private.calendar_cloud_config where reminders_enabled)
      and not exists(select from bowen_private.calendar_expiry_notices n where n.user_id=st.user_id
          and n.period_end=st.expires_at and n.days_left=0)
   then continue; end if;
   if coalesce(bal,0)<100 or not exists(select from auth.users u join public.profiles pr on pr.id=u.id
         where u.id=due.user_id and u.email_confirmed_at is not null and pr.username is not null)
   then
     update bowen_private.calendar_cloud set auto_renew=false,renewal_failed=true where user_id=due.user_id;
     continue;
   end if;
   update bowen_private.credit_accounts set balance=balance-100 where user_id=due.user_id;
   insert into bowen_private.credit_events(user_id,delta,kind,note)
       values(due.user_id,-100,'calendar_sync','日历备忘云同步 · 自动续费一个月');
   -- If scheduling was delayed, renew from the actual charge, with no back-billing.
   update bowen_private.calendar_cloud set renewal_failed=false,
       expires_at=( (case when moment-st.expires_at <= interval '5 minutes' then st.expires_at else moment end)
           at time zone 'Asia/Shanghai' + interval '1 month') at time zone 'Asia/Shanghai'
       where user_id=due.user_id;
   renewed:=renewed+1;
 end loop;
 return renewed;
end $$;
revoke all on function bowen_private.calendar_renew_due() from public,anon,authenticated,service_role;
commit;
