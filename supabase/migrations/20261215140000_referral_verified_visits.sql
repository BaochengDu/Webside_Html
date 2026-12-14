begin;
set local lock_timeout='5s';
alter table bowen_private.referral_config add column visit_enabled boolean not null default false;
do $$
declare rule text;
begin
 select pg_get_expr(conbin,conrelid) into strict rule from pg_constraint
 where conrelid='bowen_private.credit_events'::regclass and conname='credit_events_kind_check';
 alter table bowen_private.credit_events drop constraint credit_events_kind_check;
 execute 'alter table bowen_private.credit_events add constraint credit_events_kind_check check (('
  ||rule||') or kind=''referral_verified_visit'') not valid';
end $$;
-- No raw IP, browser fingerprint, or cookie is stored here.
create table bowen_private.referral_verified_visits(
 inviter_id uuid not null references bowen_private.referral_links(inviter_id) on delete cascade,
 browser_digest text not null check(browser_digest~'^[0-9a-f]{64}$'),
 visitor_id uuid,
 award_day date not null,
 primary key(inviter_id,browser_digest),
 check(visitor_id is null or inviter_id<>visitor_id)
);
create unique index referral_visit_account_once on bowen_private.referral_verified_visits(inviter_id,visitor_id) where visitor_id is not null;
create index referral_visit_daily on bowen_private.referral_verified_visits(inviter_id,award_day);
alter table bowen_private.referral_verified_visits enable row level security;
revoke all on bowen_private.referral_verified_visits from public,anon,authenticated,service_role;
create function public.bowen_referral_visit_enabled() returns boolean
language sql stable security definer set search_path='' as $$
 select coalesce((select visit_enabled from bowen_private.referral_config where singleton),false)
$$;
revoke all on function public.bowen_referral_visit_enabled() from public,anon,authenticated,service_role;
grant execute on function public.bowen_referral_visit_enabled() to service_role;
create function public.bowen_referral_verified_visit(p_token text,p_browser text,p_ticket text,p_visitor uuid) returns text
language plpgsql security definer set search_path='' as $$
declare inviter uuid; d date:=(clock_timestamp() at time zone 'Asia/Shanghai')::date;
begin
 if not public.bowen_referral_visit_enabled() then return 'disabled';end if;
 if p_token is null or p_token!~'^[a-f0-9]{32}$' or p_browser is null or p_browser!~'^[a-f0-9]{64}$' or p_ticket is null or p_ticket!~'^[a-f0-9]{64}$' then return 'invalid';end if;
 -- Spend a real, short-lived challenge ticket once. Signup-bound tickets are not accepted.
 delete from bowen_signup_private.tickets where digest=p_ticket and issued>now()-interval '2 minutes' and referral_channel is null;
 if not found then return 'invalid'; end if;
 select inviter_id into inviter from bowen_private.referral_links where token=p_token;
 if inviter is null or not bowen_private.referral_verified(inviter) then return 'missing';end if;
 if inviter=p_visitor then return 'not_eligible';end if;
 perform 1 from bowen_private.credit_accounts where user_id=inviter for update;
 if not found then return 'not_eligible';end if;
 if exists(select 1 from bowen_private.referral_verified_visits where inviter_id=inviter and (browser_digest=p_browser or visitor_id=p_visitor)) then return 'already';end if;
 -- Bound the exposure of an anonymous reward even if a browser repeatedly clears storage.
 if (select count(*) from bowen_private.referral_verified_visits where inviter_id=inviter and award_day=d)>=10 then return 'limited';end if;
 if not bowen_private.credit_transfer_fits(inviter,100) then return 'capacity';end if;
 insert into bowen_private.referral_verified_visits values(inviter,p_browser,p_visitor,d);
 update bowen_private.credit_accounts set balance=balance+100 where user_id=inviter;
 insert into bowen_private.credit_events(user_id,delta,kind) values(inviter,100,'referral_verified_visit');
 return 'awarded';
end $$;
revoke all on function public.bowen_referral_verified_visit(text,text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.bowen_referral_verified_visit(text,text,text,uuid) to service_role;
commit;
