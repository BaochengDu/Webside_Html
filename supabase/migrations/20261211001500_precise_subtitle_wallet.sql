-- STAGING ONLY until provider tariff/access and wallet/UX reconciliation. Leave 1.x unchanged.
-- Requires matched provider tariff/evidence, result replay strategy, wallet UI
-- integration and staged migration reconciliation before turn-on.
begin;
alter table bowen_private.credit_accounts add column tool_fraction_quanta numeric not null default 0
 check(tool_fraction_quanta=trunc(tool_fraction_quanta)
       and tool_fraction_quanta>=0 and tool_fraction_quanta<360000000000);

create table bowen_private.precise_tool_jobs (
 user_id uuid not null references bowen_private.credit_accounts(user_id) on delete cascade,
 request_id uuid not null,
 kind text not null check(kind in ('cloud_asr','cloud_translation')),
 payload_fingerprint text not null check(payload_fingerprint~'^[a-f0-9]{64}$'),
 rate_version text not null check(rate_version~'^[A-Za-z0-9_.:-]{1,100}$'),
 held numeric not null check(held=trunc(held) and held between 0 and 3600000000000000),
 cost numeric check(cost=trunc(cost) and cost between 0 and held),
 status text not null check(status in ('in_progress','paid','released')),
 evidence_ref text check(evidence_ref~'^[A-Za-z0-9_.:-]{1,150}$'),
 created_at timestamptz not null default clock_timestamp(),
 closed_at timestamptz,
 result_envelope text check(result_envelope is null or length(result_envelope) between 35 and 600000),
 primary key(user_id,request_id),
 check((status='in_progress')=(closed_at is null)),
 check ((status='paid')=(cost is not null and evidence_ref is not null)),
 check (status='paid' or result_envelope is null)
);
create index precise_tool_jobs_outstanding on bowen_private.precise_tool_jobs(user_id) where status='in_progress';
create index precise_tool_jobs_expiry on bowen_private.precise_tool_jobs(created_at) where status='in_progress';
create index precise_tool_jobs_daily on bowen_private.precise_tool_jobs(user_id,created_at);
create index precise_tool_jobs_history on bowen_private.precise_tool_jobs(user_id,closed_at desc) where status='paid';
alter table bowen_private.precise_tool_jobs enable row level security;
revoke all on bowen_private.precise_tool_jobs from public,anon,authenticated,service_role;

-- Provider spend protection independent of whether the user is refunded.
create table bowen_private.precise_tool_daily (
 day date not null,kind text not null check(kind in ('cloud_asr','cloud_translation')),
 attempts int not null check(attempts between 0 and 500),
 cap_quanta numeric not null check(cap_quanta=trunc(cap_quanta) and cap_quanta>=0),
 primary key(day,kind)
);
alter table bowen_private.precise_tool_daily enable row level security;
revoke all on bowen_private.precise_tool_daily from public,anon,authenticated,service_role;


create function bowen_private.precise_tool_job_view(j bowen_private.precise_tool_jobs, result text)
returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object('status',result,'request_id',j.request_id,'kind',j.kind,
   'cost_quanta',j.cost::text,'rate_version',j.rate_version,
   'balance_quanta',case when result='paid' then
     (select (a.balance::numeric*360000000000+a.tool_fraction_quanta)::text
      from bowen_private.credit_accounts a where a.user_id=j.user_id) end,
   'result_envelope',case when j.closed_at>=statement_timestamp()-interval '24 hours' then j.result_envelope end)
$$;
revoke all on function bowen_private.precise_tool_job_view(bowen_private.precise_tool_jobs,text)
 from public,anon,authenticated,service_role;

-- Spendable balance + outstanding hold must fit existing account cap.
-- Prevents lost fractions when legacy credits/new grants arrive during a held job.
create function bowen_private.precise_account_limit()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.balance::numeric*360000000000+new.tool_fraction_quanta+
   (select coalesce(sum(j.held),0) from bowen_private.precise_tool_jobs j
     where j.user_id=new.user_id and j.status='in_progress')>360000000000000000000000
 then raise numeric_value_out_of_range using message='account amount plus pending holds exceeds limit'; end if;
 return new;
end$$;
revoke all on function bowen_private.precise_account_limit() from public,anon,authenticated,service_role;
create trigger bowen_precise_account_limit before update of balance,tool_fraction_quanta on bowen_private.credit_accounts
for each row execute function bowen_private.precise_account_limit();

create function bowen_private.exclude_precise_request_from_legacy()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if exists(select 1 from bowen_private.precise_tool_jobs j where j.user_id=new.user_id and j.request_id=new.request_id)
 then raise unique_violation using message='request already belongs to the precise ledger'; end if;
 return new;
end$$;
revoke all on function bowen_private.exclude_precise_request_from_legacy() from public,anon,authenticated,service_role;
create trigger bowen_no_cross_ledger_duplicate before insert on bowen_private.credit_jobs
for each row execute function bowen_private.exclude_precise_request_from_legacy();

-- User and request IDs are derived by authenticated server code, not forwarded
-- from a billable parameter submitted by the client. Only service role can call.
create function public.bowen_begin_precise_tool(p_user uuid,p_request uuid,p_kind text,p_fingerprint text,p_rate_version text,p_max_quanta text,
 p_allow_launch boolean default true,p_day_cap_quanta text default '3600000000000000')
returns jsonb language plpgsql security definer set search_path='' as $$
declare account bowen_private.credit_accounts; job bowen_private.precise_tool_jobs;
 held_price numeric; spendable numeric; after_hold numeric; day_start timestamptz;
 day_cn date:=(clock_timestamp() at time zone 'Asia/Shanghai')::date; day_cap numeric;
begin
 if p_user is null or p_request is null or not coalesce(p_kind in ('cloud_asr','cloud_translation'),false)
   or not coalesce(p_fingerprint~'^[a-f0-9]{64}$',false)
   or not coalesce(p_rate_version~'^[A-Za-z0-9_.:-]{1,100}$',false)
   or not coalesce(p_max_quanta~'^(0|[1-9][0-9]{0,15})$',false)
   or not coalesce(p_day_cap_quanta~'^[1-9][0-9]{0,15}$',false) or p_allow_launch is null
 then return jsonb_build_object('status','invalid'); end if;
 held_price=p_max_quanta::numeric; day_cap=p_day_cap_quanta::numeric;
 if held_price>3600000000000000 or day_cap>9000000000000000 then return jsonb_build_object('status','invalid'); end if;
 select a.* into account from bowen_private.credit_accounts a where a.user_id=p_user for update;
 if not found then return jsonb_build_object('status','unverified'); end if;
 select j.* into job from bowen_private.precise_tool_jobs j where j.user_id=p_user and j.request_id=p_request;
 if found then
  if job.kind<>p_kind or job.payload_fingerprint<>p_fingerprint then return jsonb_build_object('status','conflict'); end if;
  return bowen_private.precise_tool_job_view(job,job.status);
 end if;
 if exists(select 1 from bowen_private.credit_jobs j where j.user_id=p_user and j.request_id=p_request)
 then return jsonb_build_object('status','legacy_duplicate'); end if;
 if not p_allow_launch then return jsonb_build_object('status','expired'); end if;
 spendable=account.balance::numeric*360000000000+account.tool_fraction_quanta;
 if spendable<held_price then return jsonb_build_object('status','insufficient'); end if;
 day_start=day_cn::timestamp at time zone 'Asia/Shanghai';
 if (select count(*) from bowen_private.precise_tool_jobs j where j.user_id=p_user and j.created_at>=day_start)>=100
 then return jsonb_build_object('status','daily_limit'); end if;
 insert into bowen_private.precise_tool_daily(day,kind,attempts,cap_quanta) values(day_cn,p_kind,0,0)
 on conflict(day,kind) do nothing;
 update bowen_private.precise_tool_daily set attempts=attempts+1,cap_quanta=cap_quanta+held_price
 where day=day_cn and kind=p_kind and attempts<500 and cap_quanta+held_price<=day_cap;
 if not found then return jsonb_build_object('status','daily_limit'); end if;
 after_hold=spendable-held_price;
 update bowen_private.credit_accounts set balance=div(after_hold,360000000000)::bigint,
  tool_fraction_quanta=mod(after_hold,360000000000) where user_id=p_user;
 insert into bowen_private.precise_tool_jobs(user_id,request_id,kind,payload_fingerprint,rate_version,held,status)
  values(p_user,p_request,p_kind,p_fingerprint,p_rate_version,held_price,'in_progress') returning * into job;
 return bowen_private.precise_tool_job_view(job,'launch_once');
end$$;
revoke all on function public.bowen_begin_precise_tool(uuid,uuid,text,text,text,text,boolean,text) from public,anon,authenticated,service_role;
grant execute on function public.bowen_begin_precise_tool(uuid,uuid,text,text,text,text,boolean,text) to service_role;

create function public.bowen_finish_precise_tool(p_user uuid,p_request uuid,p_outcome text,p_cost_quanta text,p_evidence_ref text,p_result_envelope text default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare account bowen_private.credit_accounts; job bowen_private.precise_tool_jobs;
 meter_cost numeric; after_release numeric;
begin
 if p_user is null or p_request is null or not coalesce(p_outcome in ('success','release','expire'),false)
 then return jsonb_build_object('status','invalid'); end if;
 select a.* into account from bowen_private.credit_accounts a where a.user_id=p_user for update;
 if not found then return jsonb_build_object('status','unverified'); end if;
 select j.* into job from bowen_private.precise_tool_jobs j where j.user_id=p_user and j.request_id=p_request for update;
 if not found then return jsonb_build_object('status','missing'); end if;
 if job.status<>'in_progress' then return bowen_private.precise_tool_job_view(job,job.status); end if;
 if p_outcome='expire' and job.created_at>clock_timestamp()-interval '15 minutes'
 then return bowen_private.precise_tool_job_view(job,'in_progress'); end if;
 if p_outcome='success' then
  if not coalesce(p_cost_quanta~'^(0|[1-9][0-9]{0,15})$',false)
    or not coalesce(p_evidence_ref~'^[A-Za-z0-9_.:-]{1,150}$',false)
    or not coalesce(length(p_result_envelope) between 35 and 600000
      and p_result_envelope~'^[A-Za-z0-9_-]+$',false)
  then return jsonb_build_object('status','unverified_usage'); end if;
  meter_cost=p_cost_quanta::numeric;
  if meter_cost>job.held then return jsonb_build_object('status','above_hold'); end if;
 else
  if p_cost_quanta is not null or p_evidence_ref is not null or p_result_envelope is not null
  then return jsonb_build_object('status','invalid'); end if;
  meter_cost=0;
 end if;
 -- Terminal job is the immutable audit row. Releasing the hold and committing
 -- the net amount is one transaction; no transient finalized user debit.
 update bowen_private.precise_tool_jobs set
   cost=case when p_outcome='success' then meter_cost else null end,
   evidence_ref=p_evidence_ref,result_envelope=p_result_envelope,
   status=case when p_outcome='success' then 'paid' else 'released' end,
   closed_at=clock_timestamp() where user_id=p_user and request_id=p_request returning * into job;
 after_release=account.balance::numeric*360000000000+account.tool_fraction_quanta+job.held-meter_cost;
 update bowen_private.credit_accounts set balance=div(after_release,360000000000)::bigint,
  tool_fraction_quanta=mod(after_release,360000000000) where user_id=p_user;
 return bowen_private.precise_tool_job_view(job,job.status);
end$$;
revoke all on function public.bowen_finish_precise_tool(uuid,uuid,text,text,text,text) from public,anon,authenticated,service_role;
grant execute on function public.bowen_finish_precise_tool(uuid,uuid,text,text,text,text) to service_role;

-- A receipt-only recovery query never launches or books usage. Called only by
-- the server after authenticating the owner and checking the signed quote.
create function public.bowen_status_precise_tool(p_user uuid,p_request uuid,p_kind text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare j bowen_private.precise_tool_jobs;
begin
 if p_user is null or p_request is null or not coalesce(p_kind in ('cloud_asr','cloud_translation'),false)
 then return jsonb_build_object('status','invalid'); end if;
 select r.* into j from bowen_private.precise_tool_jobs r where r.user_id=p_user and r.request_id=p_request and r.kind=p_kind;
 if not found then return jsonb_build_object('status','not_found'); end if;
 return bowen_private.precise_tool_job_view(j,j.status);
end$$;
revoke all on function public.bowen_status_precise_tool(uuid,uuid,text) from public,anon,authenticated,service_role;
grant execute on function public.bowen_status_precise_tool(uuid,uuid,text) to service_role;

-- Additive precision fields; old clients still receive the same whole-cent fields.
alter table bowen_private.credit_events add column delta_quanta numeric
 check(delta_quanta=trunc(delta_quanta) and abs(delta_quanta)<=360000000000000000000000);

create or replace function public.bowen_account() returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
   'username',p.username,'nickname',p.nickname,'role',p.role,
   'balance_cents',coalesce(a.balance,0),
   'balance_quanta',(coalesce(a.balance,0)::numeric*360000000000+coalesce(a.tool_fraction_quanta,0))::text,
   'member',bowen_private.is_member(),
   'permanent_member',coalesce(m.expires_at='infinity' and bowen_private.is_member(),false),
   'history',coalesce((select jsonb_agg(to_jsonb(h) order by h.created_at desc)
     from (select delta,kind,created_at from bowen_private.credit_events
           where user_id=p.id order by created_at desc,id desc limit 25) h),'[]'::jsonb),
   'wallet_history',coalesce((select jsonb_agg(to_jsonb(k) order by k.created_at desc,k.id desc)
     from (
       select events.id,events.kind,events.created_at,events.delta_quanta from (
         (select h.id::text,h.kind,h.created_at,coalesce(h.delta_quanta,h.delta::numeric*360000000000)::text as delta_quanta
          from bowen_private.credit_events h where h.user_id=p.id order by h.created_at desc,h.id desc limit 25)
         union all
         (select j.request_id::text,j.kind,j.closed_at,(-j.cost)::text
          from bowen_private.precise_tool_jobs j where j.user_id=p.id and j.status='paid'
          order by j.closed_at desc,j.request_id desc limit 25)
       ) events order by events.created_at desc,events.id desc limit 25
     ) k),'[]'::jsonb)
 ) from public.profiles p left join bowen_private.credit_accounts a on a.user_id=p.id
 left join public.memberships m on m.user_id=p.id where p.id=auth.uid()
$$;

-- A manager's explicit absolute amount must replace fractional residue as well.
-- Existing hold/cap trigger protects concurrent confirmed jobs.
create or replace function public.bowen_owner_set_balance(p_user uuid,p_balance bigint,p_reason text)
returns bigint language plpgsql security definer set search_path='' as $$
declare prior bigint; prior_fraction numeric;
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role='owner') then
   raise insufficient_privilege using message='owner access only';
 end if;
 if p_balance is null or p_balance not between 0 and 1000000000000
   or coalesce(char_length(btrim(p_reason)),0) not between 1 and 120 then
   raise exception 'invalid balance or reason';
 end if;
 select a.balance,a.tool_fraction_quanta into prior,prior_fraction
   from bowen_private.credit_accounts a where a.user_id=p_user for update;
 if not found then raise exception 'account not verified'; end if;
 update bowen_private.credit_accounts set balance=p_balance,tool_fraction_quanta=0 where user_id=p_user;
 insert into bowen_private.credit_events(user_id,delta,kind,actor,note,delta_quanta)
 values(p_user,p_balance-prior,'owner_set',auth.uid(),btrim(p_reason),(p_balance-prior)::numeric*360000000000-prior_fraction);
 return p_balance;
end
$$;

-- Optional separate maintenance. No cleanup runs as part of migration.
-- Sweep ten-plus-minute stale holds as released; store result only for an
-- authorized transport replay within 24h. Permanent job IDs prevent re-run.
create function bowen_private.sweep_precise_tools()
returns jsonb language plpgsql set search_path='' as $$
declare item record; r jsonb; released int:=0; wiped int;
begin
 for item in (select user_id,request_id from bowen_private.precise_tool_jobs
   where status='in_progress' and created_at<=clock_timestamp()-interval '15 minutes'
   order by user_id,request_id limit 100) loop
  r=public.bowen_finish_precise_tool(item.user_id,item.request_id,'expire',null,null,null);
  if r->>'status'='released' then released=released+1; end if;
 end loop;
 update bowen_private.precise_tool_jobs j set result_envelope=null
   where j.result_envelope is not null and j.closed_at<clock_timestamp()-interval '24 hours';
 get diagnostics wiped=row_count;
 return jsonb_build_object('released',released,'results_wiped',wiped);
end$$;
revoke all on function bowen_private.sweep_precise_tools() from public,anon,authenticated,service_role;

commit;
