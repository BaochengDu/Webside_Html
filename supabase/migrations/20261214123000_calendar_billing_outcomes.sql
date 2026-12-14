begin;
set local lock_timeout='5s';
-- Store the last account-wide billing outcome in the same transaction as the wallet event.
alter table bowen_private.calendar_cloud
 add column billing_outcome text check(billing_outcome in ('activated','renewed','renewal_insufficient','renewal_account')),
 add column billing_at timestamptz,
 add constraint calendar_billing_outcome_pair check((billing_outcome is null)=(billing_at is null));

create or replace function public.bowen_calendar_cloud(p_actor uuid,op text,p jsonb)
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
       'billing_outcome',st.billing_outcome,'billing_at',st.billing_at,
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
       'rev',coalesce(st.rev,0),'charged',receipt.charged,'backed_up',receipt.charged,
       'billing_outcome',case when receipt.charged then 'activation_replayed' else 'already_active' end,'auto_renew',coalesce(st.auto_renew,false),'remind_expiry',coalesce(st.remind_expiry,false),'snoozed',coalesce(st.snoozed_period=st.expires_at,false),'replayed',true,'balance_cents',bal);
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
     insert into bowen_private.calendar_cloud(user_id,expires_at,auto_renew,remind_expiry,rev,data,billing_outcome,billing_at)
       values(actor,expiration,choice,(p->>'remind_expiry')::boolean,1,snapshot,'activated',moment)
       on conflict(user_id) do update set expires_at=excluded.expires_at,auto_renew=excluded.auto_renew,
          renewal_failed=false,billing_outcome=excluded.billing_outcome,billing_at=excluded.billing_at,
          remind_expiry=excluded.remind_expiry,snoozed_period=null,rev=calendar_cloud.rev+1,data=excluded.data returning * into st;
   end if;
   insert into bowen_private.calendar_sync_requests values(actor,req,st.expires_at,changed);
   return jsonb_build_object('status','ok','active',true,'expires_at',st.expires_at,'rev',st.rev,
     'charged',changed,'backed_up',changed,
     'billing_outcome',case when changed then 'activated' else 'already_active' end,'auto_renew',st.auto_renew,'renewal_failed',st.renewal_failed,'remind_expiry',st.remind_expiry,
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
