-- Staged only. One-click generated drafts never write travel_trips or charge on failure.
begin;
set local lock_timeout='5s';
set local statement_timeout='45s';

do $ddl$
declare old_check text;
begin
 select pg_get_expr(conbin,conrelid) into strict old_check from pg_constraint
 where conrelid='bowen_private.credit_events'::regclass and conname='credit_events_kind_check';
 alter table bowen_private.credit_events drop constraint credit_events_kind_check;
 execute 'alter table bowen_private.credit_events add constraint credit_events_kind_check check (('||old_check||') or kind=''travel_generation'') not valid';
end $ddl$;

create table bowen_private.travel_generation_jobs(
 user_id uuid not null references public.profiles(id) on delete cascade,
 request_id uuid not null,
 input_hash text not null check(input_hash~'^[a-f0-9]{64}$'),
 cost integer not null check(cost between 10 and 130 and cost%10=0),
 status text not null default 'pending' check(status in('pending','paid','failed','insufficient')),
 lease uuid not null default gen_random_uuid(),
 started_at timestamptz not null,
 deadline timestamptz not null,
 closed_at timestamptz,
 sealed_draft text check(octet_length(sealed_draft) between 50 and 120000 and sealed_draft~'^[A-Za-z0-9_-]+$'),
 primary key(user_id,request_id),
 check((status='pending')=(closed_at is null)),
 check(status='paid' or sealed_draft is null)
);
create index travel_generation_requests_daily on bowen_private.travel_generation_jobs(user_id,started_at desc);
create index travel_generation_pending on bowen_private.travel_generation_jobs(user_id,deadline) where status='pending';
create index travel_generation_old_drafts on bowen_private.travel_generation_jobs(closed_at) where sealed_draft is not null;
create table bowen_private.travel_generation_budgets(
 day date primary key,
 attempts integer not null check(attempts between 1 and 80)
);
alter table bowen_private.travel_generation_jobs enable row level security;
alter table bowen_private.travel_generation_budgets enable row level security;
revoke all on bowen_private.travel_generation_jobs,bowen_private.travel_generation_budgets from public,anon,authenticated,service_role;

create function bowen_private.travel_generation_verified(p_user uuid)
returns boolean language sql stable set search_path='' as $$
 select exists(select from auth.users u join public.profiles p on p.id=u.id
 where u.id=p_user and u.email_confirmed_at is not null and p.username is not null
 and (u.banned_until is null or u.banned_until<=statement_timestamp()))
$$;
create function bowen_private.travel_generation_price(p_days integer,p_destinations integer,p_preferences integer)
returns integer language sql immutable strict set search_path='' as $$
 select case when p_days between 1 and 14 and p_destinations between 1 and 4 and p_preferences between 0 and 300
 then 10*(1+(p_days-1)/2+(p_destinations-1)+(p_preferences+99)/100) end
$$;
create function bowen_private.travel_generation_result(j bowen_private.travel_generation_jobs)
returns jsonb language sql stable set search_path='' as $$
 select case when j.status='paid' and j.closed_at>=statement_timestamp()-interval '24 hours' and j.sealed_draft is not null
             then jsonb_build_object('status','paid','cost_cents',j.cost,'sealed_draft',j.sealed_draft)
        when j.status='paid' then '{"status":"expired"}'::jsonb
        else jsonb_build_object('status',j.status) end
$$;
revoke all on function bowen_private.travel_generation_verified(uuid),bowen_private.travel_generation_price(integer,integer,integer),
 bowen_private.travel_generation_result(bowen_private.travel_generation_jobs) from public,anon,authenticated,service_role;

-- Allocate one provider attempt. The existing spendable wallet row is only
-- locked/check-read here: no debit, reserve debit, or compensating ledger event.
create function public.bowen_travel_generation_begin(
 p_user uuid,p_request uuid,p_hash text,p_days integer,p_destinations integer,p_preferences integer,
 p_expected integer,p_quote_until timestamptz
)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 cost_now integer:=bowen_private.travel_generation_price(p_days,p_destinations,p_preferences);
 j bowen_private.travel_generation_jobs; available bigint; t timestamptz; day_cn date; day_start timestamptz;
begin
 if p_user is null or p_request is null or p_hash is null or p_hash!~'^[a-f0-9]{64}$'
 or cost_now is null or p_expected is distinct from cost_now or p_quote_until is null or not isfinite(p_quote_until)
 then return '{"status":"invalid"}'; end if;
 if not bowen_private.travel_generation_verified(p_user) then return '{"status":"login"}'; end if;
 -- Both begin and finish lock wallet first, then the job.
 select a.balance into available from bowen_private.credit_accounts a where a.user_id=p_user for update;
 if not found then return '{"status":"insufficient"}'; end if;
 t:=clock_timestamp();
 day_cn:=(t at time zone 'Asia/Shanghai')::date;
 day_start:=day_cn::timestamp at time zone 'Asia/Shanghai';
 select g.* into j from bowen_private.travel_generation_jobs g where g.user_id=p_user and g.request_id=p_request for update;
 if found then
  if j.input_hash<>p_hash or j.cost<>cost_now then return '{"status":"conflict"}'; end if;
  if j.status='pending' and j.deadline<=t then
   update bowen_private.travel_generation_jobs set status='failed',closed_at=t where user_id=p_user and request_id=p_request;
   return '{"status":"failed"}';
  end if;
  return bowen_private.travel_generation_result(j);
 end if;
 if p_quote_until<=t then return '{"status":"expired"}'; end if;
 if p_quote_until>t+interval '11 minutes' then return '{"status":"invalid"}'; end if;
 if available<cost_now then return '{"status":"insufficient"}'; end if;
 update bowen_private.travel_generation_jobs set status='failed',closed_at=t
  where user_id=p_user and status='pending' and deadline<=t;
 if exists(select from bowen_private.travel_generation_jobs g where g.user_id=p_user and g.status='pending') then
  return '{"status":"pending"}';
 end if;
 if (select count(*) from bowen_private.travel_generation_jobs g where g.user_id=p_user and g.started_at>=day_start)>=4
 then return '{"status":"limited"}'; end if;
 insert into bowen_private.travel_generation_budgets as b values(day_cn,1)
 on conflict(day) do update set attempts=b.attempts+1 where b.attempts<80;
 if not found then return '{"status":"limited"}'; end if;
 insert into bowen_private.travel_generation_jobs(user_id,request_id,input_hash,cost,started_at,deadline)
 values(p_user,p_request,p_hash,cost_now,t,t+interval '90 seconds') returning * into j;
 return jsonb_build_object('status','launch_once','lease',j.lease,'cost_cents',cost_now);
end $$;

-- Successful settlement is one database transaction. Only the exact launch
-- lease can complete it. No completion without a well-formed encrypted draft.
create function public.bowen_travel_generation_finish(
 p_user uuid,p_request uuid,p_hash text,p_lease uuid,p_outcome text,p_expected integer,p_sealed_draft text
)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 j bowen_private.travel_generation_jobs; available bigint; t timestamptz; terminal text;
begin
 if p_user is null or p_request is null or p_hash is null or p_hash!~'^[a-f0-9]{64}$' or p_lease is null
 or p_expected is null or p_expected not between 10 and 130 or p_expected%10<>0
 or p_outcome is null or p_outcome not in ('success','failed')
 or (p_outcome='failed' and p_sealed_draft is not null)
 or (p_outcome='success' and (p_sealed_draft is null or octet_length(p_sealed_draft) not between 50 and 120000 or p_sealed_draft!~'^[A-Za-z0-9_-]+$'))
 then return '{"status":"invalid"}'; end if;
 select a.balance into available from bowen_private.credit_accounts a where a.user_id=p_user for update;
 select g.* into j from bowen_private.travel_generation_jobs g where g.user_id=p_user and g.request_id=p_request for update;
 if not found then return '{"status":"missing"}'; end if;
 if j.input_hash<>p_hash or j.cost<>p_expected or j.lease<>p_lease then return '{"status":"conflict"}'; end if;
 if j.status<>'pending' then return bowen_private.travel_generation_result(j); end if;
 t:=clock_timestamp();
 terminal:=case when p_outcome='failed' or t>=j.deadline or not bowen_private.travel_generation_verified(p_user) then 'failed'
                when coalesce(available,0)<j.cost then 'insufficient' else 'paid' end;
 if terminal='paid' then
  update bowen_private.credit_accounts set balance=balance-j.cost where user_id=p_user;
  insert into bowen_private.credit_events(user_id,delta,kind,actor,note)
   values(p_user,-j.cost,'travel_generation',p_user,'一键生成旅行行程');
 end if;
 update bowen_private.travel_generation_jobs set status=terminal,closed_at=t,
   sealed_draft=case when terminal='paid' then p_sealed_draft end
 where user_id=p_user and request_id=p_request returning * into j;
 return bowen_private.travel_generation_result(j);
end $$;

-- Optional server maintenance: strip old encrypted recovery payloads while
-- retaining payment/idempotency metadata and ledger events. No auto-activation.
create function public.bowen_travel_generation_prune()
returns integer language plpgsql security definer set search_path='' as $$
declare count_pruned integer;
begin
 with old as(
  select g.user_id,g.request_id from bowen_private.travel_generation_jobs g
  where sealed_draft is not null and closed_at<clock_timestamp()-interval '24 hours'
  order by closed_at limit 200 for update skip locked
 )
 update bowen_private.travel_generation_jobs as g set sealed_draft=null
 from old where g.user_id=old.user_id and g.request_id=old.request_id;
 get diagnostics count_pruned=row_count;
 return count_pruned;
end $$;

revoke all on function public.bowen_travel_generation_begin(uuid,uuid,text,integer,integer,integer,integer,timestamptz),
 public.bowen_travel_generation_finish(uuid,uuid,text,uuid,text,integer,text),
 public.bowen_travel_generation_prune() from public,anon,authenticated,service_role;
grant execute on function public.bowen_travel_generation_begin(uuid,uuid,text,integer,integer,integer,integer,timestamptz),
 public.bowen_travel_generation_finish(uuid,uuid,text,uuid,text,integer,text),
 public.bowen_travel_generation_prune() to service_role;
commit;
