begin;
set local lock_timeout='5s';
-- Existing calendar_cloud.expires_at remains the paid term; do not alter it.
-- A verified active membership provides an independent free entitlement.
alter table bowen_private.calendar_sync_requests
 add column member_activation boolean not null default false;

create function bowen_private.calendar_member_term(p_actor uuid,p_moment timestamptz)
returns timestamptz language sql stable set search_path='' as $$
 select m.expires_at from public.memberships m
   where m.user_id=p_actor and m.revoked_at is null and m.active_from<=p_moment and m.expires_at>p_moment
$$;
revoke all on function bowen_private.calendar_member_term(uuid,timestamptz) from public,anon,authenticated,service_role;

create function bowen_private.calendar_entitlement(st bowen_private.calendar_cloud,p_member timestamptz,p_moment timestamptz)
returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object('status','ok',
   'active',coalesce(st.user_id is not null and (p_member is not null or st.expires_at>p_moment),false),
   'expires_at',case when st.user_id is not null and greatest(st.expires_at,p_member) not in ('infinity','-infinity') then greatest(st.expires_at,p_member) end,
   'paid_expires_at',nullif(st.expires_at,'-infinity'::timestamptz),
   'member',p_member is not null,'member_permanent',coalesce(p_member='infinity',false),
   'member_expires_at',nullif(p_member,'infinity'::timestamptz),
   'billing_plan',case when p_member is not null then 'member' when st.expires_at>p_moment then 'paid' else 'none' end,
   'price_cents',case when p_member is not null then 0 else 100 end,
   'rev',coalesce(st.rev,0),
   'auto_renew',p_member is null and coalesce(st.auto_renew,false),
   'renewal_failed',p_member is null and coalesce(st.renewal_failed,false),
   'billing_outcome',case when p_member is null then st.billing_outcome end,
   'billing_at',case when p_member is null then st.billing_at end,
   'remind_expiry',coalesce(st.remind_expiry,false),
   'snoozed',coalesce(st.snoozed_period=st.expires_at,false))
$$;
revoke all on function bowen_private.calendar_entitlement(bowen_private.calendar_cloud,timestamptz,timestamptz) from public,anon,authenticated,service_role;

create or replace function public.bowen_calendar_cloud(p_actor uuid,op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=p_actor; st bowen_private.calendar_cloud; receipt bowen_private.calendar_sync_requests;
 moment timestamptz:=clock_timestamp(); bal bigint; req uuid; expected int; changed bool; expiration timestamptz;
 snapshot jsonb; choice boolean; member_end timestamptz; price constant bigint:=100;
begin
 if actor is null or not exists(select from auth.users u join public.profiles pr on pr.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and pr.username is not null)
 then return '{"status":"login"}'; end if;
 if not exists(select from bowen_private.calendar_cloud_config c where c.enabled) then return '{"status":"disabled"}'; end if;
 if op is null or jsonb_typeof(p) is distinct from 'object' then return '{"status":"invalid"}'; end if;
 if op in ('status','get') then
   if p<>'{}'::jsonb then return '{"status":"invalid"}'; end if;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor;
   member_end:=bowen_private.calendar_member_term(actor,moment);
   return bowen_private.calendar_entitlement(st,member_end,moment)||
     case when op='get' and st.user_id is not null and (member_end is not null or st.expires_at>moment)
          then jsonb_build_object('data',st.data) else '{}'::jsonb end;
 end if;
 if op='reminders' then
   if (select count(*) from jsonb_object_keys(p))<>1 or jsonb_typeof(p->'remind_expiry') is distinct from 'boolean'
      then return '{"status":"invalid"}'; end if;
   choice:=(p->>'remind_expiry')::boolean;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   if st.user_id is null then return '{"status":"inactive"}'; end if;
   moment:=clock_timestamp();member_end:=bowen_private.calendar_member_term(actor,moment);
   if member_end is null and st.expires_at<=moment then return '{"status":"inactive"}'; end if;
   update bowen_private.calendar_cloud a set remind_expiry=choice,
     snoozed_period=case when choice then null else a.snoozed_period end
     where a.user_id=actor returning * into st;
   return bowen_private.calendar_entitlement(st,member_end,moment);
 end if;
 if op='snooze_reminders' then
   if p<>'{}'::jsonb then return '{"status":"invalid"}'; end if;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   if not found or bowen_private.calendar_member_term(actor,clock_timestamp()) is not null
      or not st.remind_expiry or not exists(select from bowen_private.calendar_expiry_notices n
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
   if st.user_id is null then return '{"status":"inactive"}'; end if;
   moment:=clock_timestamp();member_end:=bowen_private.calendar_member_term(actor,moment);
   if choice and member_end is not null then
     return bowen_private.calendar_entitlement(st,member_end,moment)||'{"status":"membership_free"}'::jsonb;
   end if;
   if choice and st.expires_at<=moment then return '{"status":"inactive"}'; end if;
   update bowen_private.calendar_cloud a set auto_renew=choice,renewal_failed=false
     where a.user_id=actor returning * into st;
   return bowen_private.calendar_entitlement(st,member_end,moment);
 end if;
 if op='activate' then
   if (select count(*) from jsonb_object_keys(p))<>(case when p?'expect_member' then 6 else 5 end)
     or (p?'expect_member' and p->'expect_member' is distinct from 'true'::jsonb)
     or jsonb_typeof(p->'remind_expiry') is distinct from 'boolean'
     or jsonb_typeof(p->'auto_renew') is distinct from 'boolean'
     or not bowen_private.calendar_data_valid(p->'data') or p->'accepted' is distinct from 'true'::jsonb
     or coalesce(p->>'request','') !~ '^[0-9a-fA-F-]{36}$' then return '{"status":"invalid"}'; end if;
   req:=(p->>'request')::uuid;
   choice:=(p->>'auto_renew')::boolean;
   -- Keep the established lock order: wallet first, calendar second. A free
   -- activation needs no wallet, so serialize initial empty rows by account.
   select a.balance into bal from bowen_private.credit_accounts a where a.user_id=actor for update;
   if bal is null then perform from public.profiles pr where pr.id=actor for no key update; end if;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   select * into receipt from bowen_private.calendar_sync_requests r where r.user_id=actor and r.request_id=req;
   moment:=clock_timestamp();
   member_end:=bowen_private.calendar_member_term(actor,moment);
   if receipt.request_id is not null then
     return bowen_private.calendar_entitlement(st,member_end,moment)||jsonb_build_object(
       'charged',receipt.charged and member_end is null,
       'backed_up',(receipt.charged and member_end is null) or (receipt.member_activation and p?'expect_member'),'replayed',true,'balance_cents',bal,
       'billing_outcome',case when receipt.member_activation then 'member_activation_replayed'
          when receipt.charged and member_end is null then 'activation_replayed' else 'already_active' end);
   end if;
   if p?'expect_member' and member_end is null then
     return bowen_private.calendar_entitlement(st,member_end,moment)||'{"status":"membership_changed","charged":false}'::jsonb;
   end if;
   changed:=not (st.user_id is not null and (member_end is not null or st.expires_at>moment));
   if changed then
     if member_end is null and coalesce(bal,0)<price then
       return jsonb_build_object('status','insufficient','balance_cents',bal,'charged',false);
     end if;
     select jsonb_object_agg(k,(p->'data'->k)||coalesce((
          select jsonb_agg(old.entry order by old.ord)
          from jsonb_array_elements(st.data->k) with ordinality as old(entry,ord)
          where not exists(select from jsonb_array_elements(p->'data'->k) local(entry)
                           where local.entry->>'id'=old.entry->>'id')
       ),'[]'::jsonb)) into snapshot from unnest(array['notes','templates']) k;
     if not bowen_private.calendar_data_valid(snapshot) then return '{"status":"capacity"}'; end if;
     if member_end is null then
       expiration:=(moment at time zone 'Asia/Shanghai' + interval '1 month') at time zone 'Asia/Shanghai';
       update bowen_private.credit_accounts a set balance=a.balance-price where a.user_id=actor returning a.balance into bal;
       insert into bowen_private.credit_events(user_id,delta,kind,note)
         values(actor,-price,'calendar_sync','日历备忘云同步 · 一个月');
     else
       expiration:='-infinity'::timestamptz; -- no paid term; membership checked on each request
     end if;
     insert into bowen_private.calendar_cloud(user_id,expires_at,auto_renew,remind_expiry,rev,data,billing_outcome,billing_at)
       values(actor,expiration,choice and member_end is null,(p->>'remind_expiry')::boolean,1,snapshot,
              case when member_end is null then 'activated' else null end,case when member_end is null then moment else null end)
       on conflict(user_id) do update set expires_at=excluded.expires_at,auto_renew=excluded.auto_renew,
          renewal_failed=false,billing_outcome=excluded.billing_outcome,billing_at=excluded.billing_at,
          remind_expiry=excluded.remind_expiry,snoozed_period=null,rev=calendar_cloud.rev+1,data=excluded.data returning * into st;
   end if;
   insert into bowen_private.calendar_sync_requests(user_id,request_id,expires_at,charged,member_activation)
     values(actor,req,coalesce(st.expires_at,'-infinity'::timestamptz),changed and member_end is null,changed and member_end is not null);
   return bowen_private.calendar_entitlement(st,member_end,moment)||jsonb_build_object(
     'charged',changed and member_end is null,'backed_up',changed and (member_end is null or p?'expect_member'),'replayed',false,'balance_cents',bal,
     'billing_outcome',case when not changed then 'already_active' when member_end is not null then 'member_activated' else 'activated' end);
 end if;
 if op='put' then
   if (select count(*) from jsonb_object_keys(p))<>2 or jsonb_typeof(p->'rev') is distinct from 'number'
      or (p->>'rev') !~ '^[0-9]{1,10}$' then return '{"status":"invalid"}'; end if;
   expected:=(p->>'rev')::int;
   if not bowen_private.calendar_data_valid(p->'data') then return '{"status":"invalid"}'; end if;
   select * into st from bowen_private.calendar_cloud a where a.user_id=actor for update;
   if st.user_id is null then return '{"status":"inactive"}'; end if;
   moment:=clock_timestamp();member_end:=bowen_private.calendar_member_term(actor,moment);
   if member_end is null and st.expires_at<=moment then return '{"status":"inactive"}'; end if;
   if st.rev<>expected then return jsonb_build_object('status','conflict','rev',st.rev); end if;
   if st.data is distinct from p->'data' then
     update bowen_private.calendar_cloud a set rev=a.rev+1,data=p->'data' where a.user_id=actor returning * into st;
   end if;
   return bowen_private.calendar_entitlement(st,member_end,moment);
 end if;
 return '{"status":"invalid"}';
exception when invalid_text_representation or numeric_value_out_of_range then return '{"status":"invalid"}';
end $$;
create or replace function public.bowen_calendar_auto(p_actor uuid,op text,p jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare st bowen_private.calendar_cloud;gone jsonb;
begin
 if p_actor is null or not exists (select from auth.users u join public.profiles pr on pr.id=u.id
   where u.id=p_actor and u.email_confirmed_at is not null and pr.username is not null)
 then return '{"status":"login"}';end if;
 if not exists(select from bowen_private.calendar_cloud_config c where c.enabled) then return '{"status":"disabled"}';end if;
 if jsonb_typeof(p) is distinct from 'object' then return '{"status":"invalid"}';end if;
 if op='sync_pull' then
  if (select count(*) from jsonb_object_keys(p))<>1 or not bowen_private.calendar_sync_id_lists(p->'ids') then return '{"status":"invalid"}';end if;
  select * into st from bowen_private.calendar_cloud c where c.user_id=p_actor for share;
  if not found or (st.expires_at<=clock_timestamp() and bowen_private.calendar_member_term(p_actor,clock_timestamp()) is null) then return '{"status":"inactive"}';end if;
  select jsonb_object_agg(k.bucket,coalesce((
   select jsonb_agg(d.record_id order by d.record_id) from bowen_private.calendar_deleted d
   where d.user_id=p_actor and d.bucket=k.bucket and (p->'ids'->k.bucket) ? d.record_id
  ),'[]'::jsonb)) into gone from unnest(array['notes','templates']) k(bucket);
  return jsonb_build_object('status','ok','active',true,'rev',st.rev,'data',st.data,'deleted',gone);
 elsif op='sync_push' then
  if (select count(*) from jsonb_object_keys(p))<>3 or not bowen_private.calendar_sync_id_lists(p->'deleted')
   or jsonb_typeof(p->'rev') is distinct from 'number' or (p->>'rev') !~ '^[0-9]{1,10}$'
   or not bowen_private.calendar_data_valid(p->'data') then return '{"status":"invalid"}';end if;
  select * into st from bowen_private.calendar_cloud c where c.user_id=p_actor for update;
  if not found or (st.expires_at<=clock_timestamp() and bowen_private.calendar_member_term(p_actor,clock_timestamp()) is null) then return '{"status":"inactive"}';end if;
  if st.rev<>(p->>'rev')::int then return jsonb_build_object('status','conflict','rev',st.rev);end if;
  insert into bowen_private.calendar_deleted(user_id,bucket,record_id)
  select p_actor,k.bucket,ids.entry from unnest(array['notes','templates']) k(bucket)
  cross join lateral jsonb_array_elements_text(p->'deleted'->k.bucket) ids(entry)
  union
  select p_actor,k.bucket,older.doc->>'id' from unnest(array['notes','templates']) k(bucket)
  cross join lateral jsonb_array_elements(st.data->k.bucket) older(doc)
  where not exists(select from jsonb_array_elements(p->'data'->k.bucket) newer(doc) where newer.doc->>'id'=older.doc->>'id')
  on conflict do nothing;
  update bowen_private.calendar_cloud c set rev=c.rev+1,data=p->'data' where c.user_id=p_actor returning * into st;
  return jsonb_build_object('status','ok','active',true,'rev',st.rev,'data',st.data);
 end if;
 return '{"status":"invalid"}';
exception when numeric_value_out_of_range then return '{"status":"invalid"}';
end $$;
create or replace function bowen_private.calendar_send_expiry_notices(moment timestamptz default clock_timestamp())
returns integer language plpgsql security definer set search_path='' as $$
declare due record; st bowen_private.calendar_cloud; local_time timestamp:=moment at time zone 'Asia/Shanghai';
 day_start date:=local_time::date; local_expiry timestamp; left_days integer; message text; n integer:=0;
begin
 if not exists(select from bowen_private.calendar_cloud_config where enabled and reminders_enabled) then return 0; end if;
 for due in select c.user_id from bowen_private.calendar_cloud c where c.remind_expiry
      and c.snoozed_period is distinct from c.expires_at
      and bowen_private.calendar_member_term(c.user_id,moment) is null
      and c.expires_at >= (day_start::timestamp at time zone 'Asia/Shanghai')
      and c.expires_at < ((day_start+4)::timestamp at time zone 'Asia/Shanghai')
      and (local_time::time >= time '09:00' or (c.expires_at at time zone 'Asia/Shanghai')::date=day_start)
      and not exists(select from bowen_private.calendar_expiry_notices d where d.user_id=c.user_id
          and d.period_end=c.expires_at and d.days_left=(c.expires_at at time zone 'Asia/Shanghai')::date-day_start)
      and exists(select from auth.users u join public.profiles pr on pr.id=u.id
           where u.id=c.user_id and u.email_confirmed_at is not null and pr.username is not null)
      order by c.expires_at,c.user_id limit 150 loop
   select * into st from bowen_private.calendar_cloud where user_id=due.user_id for update skip locked;
   if not found or not st.remind_expiry or st.snoozed_period=st.expires_at
      or bowen_private.calendar_member_term(st.user_id,moment) is not null then continue; end if;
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
create or replace function bowen_private.calendar_renew_due()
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
   if bowen_private.calendar_member_term(due.user_id,moment) is not null then
     -- Member benefit replaces this scheduled debit; do not carry an expired
     -- paid opt-in across the free term into an automatic future debit.
     update bowen_private.calendar_cloud set auto_renew=false,renewal_failed=false where user_id=due.user_id;
     continue;
   end if;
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
     update bowen_private.calendar_cloud set auto_renew=false,renewal_failed=true,
       billing_outcome=case when coalesce(bal,0)<100 then 'renewal_insufficient' else 'renewal_account' end,
       billing_at=moment where user_id=due.user_id;
     continue;
   end if;
   update bowen_private.credit_accounts set balance=balance-100 where user_id=due.user_id;
   insert into bowen_private.credit_events(user_id,delta,kind,note)
       values(due.user_id,-100,'calendar_sync','日历备忘云同步 · 自动续费一个月');
   -- If scheduling was delayed, renew from the actual charge, with no back-billing.
   update bowen_private.calendar_cloud set renewal_failed=false,billing_outcome='renewed',billing_at=moment,
       expires_at=( (case when moment-st.expires_at <= interval '5 minutes' then st.expires_at else moment end)
           at time zone 'Asia/Shanghai' + interval '1 month') at time zone 'Asia/Shanghai'
       where user_id=due.user_id;
   renewed:=renewed+1;
 end loop;
 return renewed;
end $$;
commit;
