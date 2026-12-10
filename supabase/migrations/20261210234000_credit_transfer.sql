-- Staged only. Apply after profile-network and chat retention; no cash/payment rails.
begin;

alter table bowen_private.credit_events drop constraint credit_events_kind_check;
alter table bowen_private.credit_events add constraint credit_events_kind_check
 check(kind in ('welcome','owner_set','cloud_asr','cloud_translation','refund','transfer_out','transfer_in'));

-- Defense in depth: an authenticated client calling PostgREST directly
-- cannot bypass the default-off switch while the gateway route is staged.
create table bowen_private.credit_transfer_config(
 singleton boolean primary key default true check(singleton),
 enabled boolean not null default false
);
insert into bowen_private.credit_transfer_config default values;
alter table bowen_private.credit_transfer_config enable row level security;
revoke all on bowen_private.credit_transfer_config from public,anon,authenticated,service_role;

-- The immutable wallet transfer survives thread deletion; the spend key remains
-- unique no matter how long ago the visible chat card expired.
create table bowen_private.credit_transfers (
 id uuid primary key default gen_random_uuid(),
 sender uuid not null references bowen_private.credit_accounts(user_id) on delete cascade,
 recipient uuid references bowen_private.credit_accounts(user_id) on delete set null,
 recipient_handle text not null check(recipient_handle~'^[a-z0-9_]{3,32}$'),
 request_id uuid not null check(request_id::text~'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'),
 thread_id uuid references bowen_private.dm_threads(id) on delete set null,
 amount_cents bigint not null check(amount_cents between 1 and 1000000),
 outcome text not null default 'sent' check(outcome in ('sent','denied','insufficient','capacity')),
 created_at timestamptz not null default clock_timestamp(),
 check(sender<>recipient),
 unique(sender,request_id)
);
create index credit_transfers_thread_log on bowen_private.credit_transfers(thread_id,created_at desc,id desc) where outcome='sent';
create index credit_transfers_sender_attempts on bowen_private.credit_transfers(sender,created_at desc);
alter table bowen_private.credit_transfers enable row level security;
revoke all on bowen_private.credit_transfers from public,anon,authenticated,service_role;

-- With both wallet rows already locked, account for pending reservations so the
-- recipient never loses refund headroom. Optional precise metering uses the same
-- account row as its lock; preserve its fractions and do not count holds as spendable.
create function bowen_private.credit_transfer_fits(peer uuid, cents bigint)
returns boolean language plpgsql set search_path='' as $$
declare current_cents bigint;
 legacy_holds numeric;
 precise_reserved numeric:=0;
begin
 select a.balance into current_cents from bowen_private.credit_accounts a where a.user_id=peer;
 if not found then return false; end if;
 select coalesce(sum(j.cost),0) into legacy_holds from bowen_private.credit_jobs j
 where j.user_id=peer and j.status='pending';
 if to_regclass('bowen_private.precise_tool_jobs') is not null then
  execute 'select a.tool_fraction_quanta + (select coalesce(sum(j.held),0)
    from bowen_private.precise_tool_jobs j where j.user_id=$1 and j.status=''in_progress'')
    from bowen_private.credit_accounts a where a.user_id=$1' into precise_reserved using peer;
 end if;
 return ((current_cents::numeric+cents+legacy_holds)*360000000000+precise_reserved)<=360000000000000000000000;
end$$;
revoke all on function bowen_private.credit_transfer_fits(uuid,bigint) from public,anon,authenticated,service_role;

create function bowen_private.credit_transfer_reply(x bowen_private.credit_transfers, replay boolean)
returns jsonb language sql stable set search_path='' as $$
 select case when x.outcome='sent' then
   jsonb_build_object('status','sent','request_id',x.request_id,'recipient',x.recipient_handle,
    'amount_cents',x.amount_cents,'balance_cents',(select balance from bowen_private.credit_accounts a where a.user_id=x.sender),
    'thread_id',x.thread_id,'replayed',replay)
 else jsonb_build_object('status','rejected','request_id',x.request_id,'code',x.outcome,
    'recipient',x.recipient_handle,'amount_cents',x.amount_cents) end
$$;
revoke all on function bowen_private.credit_transfer_reply(bowen_private.credit_transfers,boolean) from public,anon,authenticated,service_role;

create function bowen_private.credit_transfer_reject(a uuid,recipient text,request uuid,amount bigint,reason text)
returns jsonb language plpgsql set search_path='' as $$
declare row bowen_private.credit_transfers;
begin
 insert into bowen_private.credit_transfers(sender,recipient_handle,request_id,amount_cents,outcome)
 values(a,recipient,request,amount,reason) returning * into row;
 return bowen_private.credit_transfer_reply(row,false);
end$$;
revoke all on function bowen_private.credit_transfer_reject(uuid,text,uuid,bigint,text) from public,anon,authenticated,service_role;

create function public.bowen_credit_transfer(p_recipient text,p_amount text,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); actor_handle text; peer uuid; rid uuid; amount_cents bigint;
 old bowen_private.credit_transfers; actual numeric; available bigint; stamp timestamptz;
begin
 select p.username into actor_handle from public.profiles p join auth.users u on u.id=p.id
  where p.id=actor and u.email_confirmed_at is not null and p.username is not null;
 if not found then return jsonb_build_object('status','login'); end if;
 if not coalesce(p_recipient~'^[a-z0-9_]{3,32}$',false)
    or not coalesce(p_amount~'^(0|[1-9][0-9]{0,4})(\.[0-9]{1,2})?$',false)
    or not coalesce(p_request::text~'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',false)
 then return jsonb_build_object('status','invalid'); end if;
 if p_recipient=actor_handle then return jsonb_build_object('status','self'); end if;
 actual=p_amount::numeric*100;
 if actual not between 1 and 1000000 or actual<>trunc(actual) then return jsonb_build_object('status','invalid'); end if;
 amount_cents=actual::bigint;
 -- Serialize a sender's idempotency keys even if blank/wrong retries name another recipient.
 perform pg_advisory_xact_lock(hashtextextended(actor::text,4081));
 select * into old from bowen_private.credit_transfers x where x.sender=actor and x.request_id=p_request;
 if found then
  if old.recipient_handle<>p_recipient or old.amount_cents<>amount_cents then return jsonb_build_object('status','conflict'); end if;
  return bowen_private.credit_transfer_reply(old,true);
 end if;
 perform 1 from bowen_private.credit_transfer_config cfg where cfg.singleton and cfg.enabled for share;
 if not found then return jsonb_build_object('status','disabled'); end if;
 if not exists(select 1 from bowen_private.credit_accounts where user_id=actor)
 then return jsonb_build_object('status','login'); end if;
 if (select count(*) from bowen_private.credit_transfers x where x.sender=actor and x.created_at>=now()-interval '24 hours')>=60
 then return jsonb_build_object('status','limited'); end if;
 select p.id into peer from public.profiles p join auth.users u on u.id=p.id
 where p.username=p_recipient and u.email_confirmed_at is not null and p.id<>actor;
 if not found then return bowen_private.credit_transfer_reject(actor,p_recipient,p_request,amount_cents,'denied'); end if;
 -- Exactly the same pair lock as follow, unfollow, block and friend chat.
 perform pg_advisory_xact_lock(hashtextextended(least(actor,peer)::text||greatest(actor,peer)::text,4071));
 if not bowen_private.is_mutual_follow(actor,peer) or exists(
  select 1 from bowen_private.dm_blocks b where (b.blocker,b.blocked) in ((actor,peer),(peer,actor))
 ) then return bowen_private.credit_transfer_reject(actor,p_recipient,p_request,amount_cents,'denied'); end if;
 -- Always acquire both account rows in immutable UUID order. Legacy and precise
 -- charges also lock the account row, so no overlapping spend can overdraw.
 perform 1 from bowen_private.credit_accounts a
 where a.user_id in (actor,peer) order by a.user_id for update;
 select balance into available from bowen_private.credit_accounts where user_id=actor;
 if not found then return jsonb_build_object('status','login'); end if;
 -- Re-check verification after locks, so a stale prior lookup is not enough.
 if not exists(select 1 from auth.users u where u.id=actor and u.email_confirmed_at is not null)
 then return jsonb_build_object('status','login'); end if;
 if not exists(select 1 from auth.users u where u.id=peer and u.email_confirmed_at is not null)
 then return bowen_private.credit_transfer_reject(actor,p_recipient,p_request,amount_cents,'denied'); end if;
 if available<amount_cents then return bowen_private.credit_transfer_reject(actor,p_recipient,p_request,amount_cents,'insufficient'); end if;
 if not bowen_private.credit_transfer_fits(peer,amount_cents) then return bowen_private.credit_transfer_reject(actor,p_recipient,p_request,amount_cents,'capacity'); end if;
 rid=bowen_private.dm_ensure_friend_thread(actor,peer);
 if rid is null then raise exception 'transfer has no chat thread'; end if;
 stamp=clock_timestamp();
 update bowen_private.credit_accounts set balance=balance-amount_cents where user_id=actor returning balance into available;
 update bowen_private.credit_accounts set balance=balance+amount_cents where user_id=peer;
 if not found then raise exception 'transfer has no recipient wallet'; end if;
 insert into bowen_private.credit_events(user_id,delta,kind,actor,note,created_at)
 values(actor,-amount_cents,'transfer_out',actor,p_recipient,stamp),
       (peer,amount_cents,'transfer_in',actor,actor_handle,stamp);
 insert into bowen_private.credit_transfers(sender,recipient,recipient_handle,request_id,thread_id,amount_cents,created_at)
 values(actor,peer,p_recipient,p_request,rid,amount_cents,stamp) returning * into old;
 update bowen_private.dm_threads set updated_at=greatest(updated_at,stamp) where id=rid;
 return bowen_private.credit_transfer_reply(old,false);
end$$;
revoke all on function public.bowen_credit_transfer(text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.bowen_credit_transfer(text,text,uuid) to authenticated;

create function public.bowen_credit_transfer_status(p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); x bowen_private.credit_transfers;
begin
 if actor is null or not exists(select 1 from public.profiles p join auth.users u on u.id=p.id
  where p.id=actor and u.email_confirmed_at is not null and p.username is not null)
 then return jsonb_build_object('status','login'); end if;
 if not coalesce(p_request::text~'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',false)
 then return jsonb_build_object('status','invalid'); end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,4081));
 select * into x from bowen_private.credit_transfers t where t.sender=actor and t.request_id=p_request;
 if not found then return jsonb_build_object('status','not_found'); end if;
 return bowen_private.credit_transfer_reply(x,true);
end$$;
revoke all on function public.bowen_credit_transfer_status(uuid) from public,anon,authenticated,service_role;
grant execute on function public.bowen_credit_transfer_status(uuid) to authenticated;

create function public.bowen_credit_transfer_cards(p_thread uuid,p_before timestamptz default null,p_before_id uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); result jsonb; has_more boolean;
begin
 if actor is null or not exists(select 1 from public.profiles p join auth.users u on u.id=p.id
   where p.id=actor and u.email_confirmed_at is not null and p.username is not null)
 then return jsonb_build_object('status','login'); end if;
 if p_thread is null or (p_before is null)<>(p_before_id is null) then return jsonb_build_object('status','invalid'); end if;
 if not exists(select 1 from bowen_private.dm_threads t where t.id=p_thread and actor in (t.first_user,t.second_user))
 then return jsonb_build_object('status','missing'); end if;
 -- Follow or block changes do not rewrite old history. Only the two account
 -- participants can read trusted cards and only during their chat window.
 select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc,q.id desc),'[]'::jsonb),count(*)>30
 into result,has_more from (
  select x.id,x.amount_cents,x.sender=actor as mine,x.created_at
  from bowen_private.credit_transfers x
  where x.thread_id=p_thread and x.outcome='sent' and actor in (x.sender,x.recipient)
   and x.created_at>=bowen_private.chat_history_cutoff()
   and (p_before is null or (x.created_at,x.id)<(p_before,p_before_id))
  order by x.created_at desc,x.id desc limit 31
 ) q;
 return jsonb_build_object('status','ok','items',result-30,'has_more',has_more);
end$$;
revoke all on function public.bowen_credit_transfer_cards(uuid,timestamptz,uuid) from public,anon,authenticated,service_role;
grant execute on function public.bowen_credit_transfer_cards(uuid,timestamptz,uuid) to authenticated;
-- No ledger/write/lock probe; this authenticates the caller and checks the
-- versioned contract before a client exposes the wallet transfer control.
create function public.bowen_credit_transfer_capabilities()
returns jsonb language sql stable security definer set search_path='' as $$
 select case when not exists (
    select 1 from public.profiles p join auth.users u on u.id=p.id
     join bowen_private.credit_accounts a on a.user_id=p.id
    where p.id=auth.uid() and p.username is not null and u.email_confirmed_at is not null
 ) then jsonb_build_object('status','login')
 when has_function_privilege('authenticated',to_regprocedure('public.bowen_credit_transfer(text,text,uuid)'),'EXECUTE')
  and has_function_privilege('authenticated',to_regprocedure('public.bowen_credit_transfer_status(uuid)'),'EXECUTE')
  and has_function_privilege('authenticated',to_regprocedure('public.bowen_credit_transfer_cards(uuid,timestamptz,uuid)'),'EXECUTE')
  and to_regprocedure('bowen_private.is_mutual_follow(uuid,uuid)') is not null
  and to_regprocedure('bowen_private.chat_history_cutoff()') is not null
  and to_regclass('bowen_private.credit_transfers') is not null
  and exists(select 1 from bowen_private.credit_transfer_config cfg where cfg.singleton and cfg.enabled)
 then jsonb_build_object('status','ready','version',1)
 else jsonb_build_object('status','disabled') end
$$;
revoke all on function public.bowen_credit_transfer_capabilities() from public,anon,authenticated,service_role;
grant execute on function public.bowen_credit_transfer_capabilities() to authenticated;
notify pgrst, 'reload schema';
commit;
