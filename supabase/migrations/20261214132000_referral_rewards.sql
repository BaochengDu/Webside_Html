begin;
set local lock_timeout='5s';
set local statement_timeout='45s';

-- Add event kinds without assuming what other Wallet migrations are installed.
do $ddl$
declare existing text;
begin
 select pg_get_expr(c.conbin,c.conrelid) into strict existing
 from pg_constraint c where c.conrelid='bowen_private.credit_events'::regclass
   and c.conname='credit_events_kind_check' and c.contype='c';
 alter table bowen_private.credit_events drop constraint credit_events_kind_check;
 execute 'alter table bowen_private.credit_events add constraint credit_events_kind_check check (('||existing||
  ') or kind in (''referral_share_proof'',''referral_registration_inviter'',''referral_registration_new'')) not valid';
end $ddl$;

create table bowen_private.referral_config (
 singleton boolean primary key default true check(singleton),
 generic_registration_enabled boolean not null default false,
 screenshot_enabled boolean not null default false
);
insert into bowen_private.referral_config default values;

create table bowen_private.referral_links (
 id uuid not null default gen_random_uuid() unique,
 inviter_id uuid primary key references public.profiles(id) on delete cascade,
 token text unique not null default replace(gen_random_uuid()::text,'-','') check(token~'^[0-9a-f]{32}$'),
 created_at timestamptz not null default now()
);
create table bowen_private.referral_share_proofs (
 account_id uuid primary key,
 proof_digest text not null unique check(proof_digest~'^[0-9a-f]{64}$'),
 awarded_at timestamptz not null default now()
);
-- No dependency on auth.users here: the signup hook runs before auth INSERT,
-- and deleting an account must not make an already-paid attribution reusable.
create table bowen_private.referral_signup_origins (
 new_user uuid primary key,
 channel text not null check(channel in ('generic','travel')),
 inviter_id uuid not null,
 evidence uuid not null,
 bound_at timestamptz not null default now(),
 check(new_user<>inviter_id)
);
create table bowen_private.referral_registration_awards (
 new_user uuid primary key references bowen_private.referral_signup_origins(new_user),
 channel text not null check(channel in ('generic','travel')),
 inviter_id uuid not null,
 evidence uuid not null,
 awarded_at timestamptz not null default now()
);
alter table bowen_signup_private.tickets add column referral_channel text,
 add column referral_inviter uuid,add column referral_evidence uuid,
 add constraint referral_ticket_consistency check (
   (referral_channel is null and referral_inviter is null and referral_evidence is null)
   or (referral_channel is not null and referral_channel in ('generic','travel')
       and referral_inviter is not null and referral_evidence is not null)
 );
alter table bowen_private.referral_config enable row level security;
alter table bowen_private.referral_links enable row level security;
alter table bowen_private.referral_share_proofs enable row level security;
alter table bowen_private.referral_signup_origins enable row level security;
alter table bowen_private.referral_registration_awards enable row level security;
revoke all on bowen_private.referral_config,bowen_private.referral_links,bowen_private.referral_share_proofs,
 bowen_private.referral_signup_origins,bowen_private.referral_registration_awards from public,anon,authenticated,service_role;
-- Validate existing rows later outside a rollout window; new events are already checked.

create function bowen_private.referral_verified(p_uid uuid) returns boolean
language sql stable set search_path='' as $$
 select exists(select 1 from auth.users u
 where u.id=p_uid and u.email_confirmed_at is not null and u.email is not null
   and lower(u.email) not like '%@accounts.invalid'
   and not coalesce(u.raw_app_meta_data ? 'bowen_owner_create_v1',false)
   and (u.banned_until is null or u.banned_until<=now()))
$$;

create function public.bowen_referral_link(p_actor uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare link_token text;
declare cfg bowen_private.referral_config%rowtype;
begin
 select * into cfg from bowen_private.referral_config;
 if not (coalesce(cfg.generic_registration_enabled,false) or coalesce(cfg.screenshot_enabled,false)) then
  return jsonb_build_object('status','disabled');
 end if;
 if not bowen_private.referral_verified(p_actor) then return jsonb_build_object('status','not_eligible'); end if;
 insert into bowen_private.referral_links(inviter_id) values(p_actor) on conflict(inviter_id) do nothing;
 select token into strict link_token from bowen_private.referral_links where inviter_id=p_actor;
 return jsonb_build_object('status','ok','token',link_token,'registration_enabled',cfg.generic_registration_enabled,
   'screenshot_enabled',cfg.screenshot_enabled,'visit_enabled',false,'screenshot_claimed',
   exists(select 1 from bowen_private.referral_share_proofs where account_id=p_actor));
end $$;

create function public.bowen_referral_preview(p_token text) returns jsonb
language sql stable security definer set search_path='' as $$
 select case when p_token~'^[0-9a-f]{32}$' and exists(select 1 from bowen_private.referral_links l
  where l.token=p_token and bowen_private.referral_verified(l.inviter_id)) then
  jsonb_build_object('status','ok','registration_enabled',
    coalesce((select generic_registration_enabled from bowen_private.referral_config),false),'visit_enabled',false)
 else jsonb_build_object('status','missing') end
$$;

create function public.bowen_referral_proof(p_actor uuid,p_digest text) returns text
language plpgsql security definer set search_path='' as $$
begin
 if not coalesce((select screenshot_enabled from bowen_private.referral_config),false) then return 'disabled'; end if;
 if p_digest is null or p_digest!~'^[0-9a-f]{64}$' or not bowen_private.referral_verified(p_actor) then return 'not_eligible'; end if;
 if not exists(select 1 from bowen_private.referral_links where inviter_id=p_actor) then return 'not_eligible'; end if;
 perform 1 from bowen_private.credit_accounts where user_id=p_actor for update;
 if not found then return 'not_eligible'; end if;
 if exists(select 1 from bowen_private.referral_share_proofs where account_id=p_actor) then return 'already'; end if;
 if not bowen_private.credit_transfer_fits(p_actor,100) then return 'capacity'; end if;
 insert into bowen_private.referral_share_proofs(account_id,proof_digest) values(p_actor,p_digest)
  on conflict do nothing;
 if not found then return 'already_proof'; end if;
 update bowen_private.credit_accounts set balance=balance+100 where user_id=p_actor;
 insert into bowen_private.credit_events(user_id,delta,kind) values(p_actor,100,'referral_share_proof');
 return 'awarded';
end $$;

create function public.bowen_referral_attach_signup_ticket(p_digest text,p_channel text,p_token text) returns text
language plpgsql security definer set search_path='' as $$
declare inviter uuid;
declare share_id uuid;
begin
 if p_digest is null or p_digest!~'^[0-9a-f]{64}$' or p_token is null or p_token!~'^[A-Za-z0-9_-]{32}$' then return 'missing'; end if;
 if p_channel='generic' then
  if not coalesce((select generic_registration_enabled from bowen_private.referral_config),false) then return 'disabled'; end if;
  select l.inviter_id,l.id into inviter,share_id from bowen_private.referral_links l where token=p_token;
 elsif p_channel='travel' and to_regprocedure('bowen_private.referral_validate_travel_signup(text)') is not null then
  execute 'select x.inviter_id,x.evidence from bowen_private.referral_validate_travel_signup($1) x' into inviter,share_id using p_token;
 else return 'missing'; end if;
 if inviter is null or share_id is null or not bowen_private.referral_verified(inviter) then return 'missing'; end if;

 -- The HTTP CAPTCHA verifier has not exposed the random ticket to the browser
 -- at this point. A separate request cannot choose or change its attribution.
 update bowen_signup_private.tickets set referral_channel=p_channel,referral_inviter=inviter,referral_evidence=share_id
  where digest=p_digest and issued>now()-interval '2 minutes' and referral_channel is null;
 if not found then return 'missing'; end if;
 return 'bound';
end $$;

-- Preserve the existing image CAPTCHA requirement; take ownership of the
-- attribution only as that exact valid one-time ticket is spent by Auth.
create or replace function public.bowen_signup_captcha_hook(event jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare proof text := event#>>'{user,user_metadata,bowen_signup_ticket}';
declare subject text := event#>>'{user,id}';
declare src bowen_signup_private.tickets%rowtype;
begin
 if proof is not null and proof~'^[a-f0-9]{64}$' then
  delete from bowen_signup_private.tickets
   where digest=pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(proof,'UTF8')),'hex') and issued>now()-interval '2 minutes'
   returning * into src;
  if found then
   if src.referral_channel is not null and subject~'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then
    if subject::uuid<>src.referral_inviter and not exists(select 1 from auth.users u where u.id=subject::uuid) then
     insert into bowen_private.referral_signup_origins(new_user,channel,inviter_id,evidence)
      values(subject::uuid,src.referral_channel,src.referral_inviter,src.referral_evidence)
      on conflict(new_user) do nothing;
    end if;
   end if;
   return '{}'::jsonb;
  end if;
 end if;
 return pg_catalog.jsonb_build_object('error',pg_catalog.jsonb_build_object('http_code',403,'message','请先完成注册页的图形验证。'));
end $$;

-- Shared authority. This must be called by the travel first-save transaction
-- only after validating eligibility (including expiry and exact link row).
-- No app role gets EXECUTE, and all callers prelock wallets in UUID order.
create function bowen_private.referral_award_new_registration(p_new uuid,p_inviter uuid,p_channel text,p_evidence uuid) returns text
language plpgsql security definer set search_path='' as $$
declare wallet_count int;
begin
 if p_new is null or p_inviter is null or p_new=p_inviter then return 'not_eligible'; end if;
 if not exists(select 1 from bowen_private.referral_signup_origins n join auth.users u on u.id=n.new_user
  where n.new_user=p_new and n.inviter_id=p_inviter and n.channel=p_channel and n.evidence=p_evidence
   and abs(extract(epoch from (u.created_at-n.bound_at)))<=600) then return 'missing'; end if;
 if not bowen_private.referral_verified(p_new) or not bowen_private.referral_verified(p_inviter)
   or (p_channel='generic' and not coalesce((select generic_registration_enabled from bowen_private.referral_config),false)) then return 'not_eligible'; end if;
 perform 1 from bowen_private.credit_accounts where user_id in (p_new,p_inviter) order by user_id for update;
 get diagnostics wallet_count=row_count;
 if exists(select 1 from bowen_private.referral_registration_awards where new_user=p_new) then return 'already'; end if;
 if wallet_count<>2 or not bowen_private.credit_transfer_fits(p_new,500)
   or not bowen_private.credit_transfer_fits(p_inviter,1000) then return 'capacity'; end if;
 insert into bowen_private.referral_registration_awards(new_user,inviter_id,channel,evidence)
  values(p_new,p_inviter,p_channel,p_evidence) on conflict(new_user) do nothing;
 if not found then return 'already'; end if;
 update bowen_private.credit_accounts set balance=balance+case when user_id=p_new then 500 else 1000 end
  where user_id in (p_new,p_inviter);
 insert into bowen_private.credit_events(user_id,delta,kind)
  values(p_new,500,'referral_registration_new'),(p_inviter,1000,'referral_registration_inviter');
 return 'awarded';
end $$;

create function bowen_private.referral_on_confirm() returns trigger
language plpgsql security definer set search_path='' as $$
declare origin bowen_private.referral_signup_origins%rowtype;
begin
 if new.email_confirmed_at is null then return new; end if;
 select * into origin from bowen_private.referral_signup_origins n where n.new_user=new.id and n.channel='generic';
 if found then
  -- Missing capacity never breaks verification; generic registration_status may retry.
  -- A failed reward subtransaction leaves both Wallets and the claim unchanged.
  begin
   perform bowen_private.referral_award_new_registration(new.id,origin.inviter_id,'generic',origin.evidence);
  exception when serialization_failure or deadlock_detected or check_violation or lock_not_available then
   null;
  end;
 end if;
 return new;
end $$;
create trigger zz_bowen_referral_confirm
 after insert or update of email_confirmed_at on auth.users
 for each row execute function bowen_private.referral_on_confirm();

create function public.bowen_referral_registration_status(p_actor uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare origin bowen_private.referral_signup_origins%rowtype;
declare state text;
begin
 if not bowen_private.referral_verified(p_actor) then return jsonb_build_object('status','not_eligible'); end if;
 if exists(select 1 from bowen_private.referral_registration_awards where new_user=p_actor) then
  return jsonb_build_object('status','awarded','coins',5);
 end if;
 select * into origin from bowen_private.referral_signup_origins n where new_user=p_actor;
 if not found then return jsonb_build_object('status','missing'); end if;
 if origin.channel='travel' then return jsonb_build_object('status','awaiting_travel_save'); end if;
 state:=bowen_private.referral_award_new_registration(p_actor,origin.inviter_id,'generic',origin.evidence);
 if state in ('already','awarded') then return jsonb_build_object('status','awarded','coins',5); end if;
 return jsonb_build_object('status',state);
end $$;

revoke all on function bowen_private.referral_verified(uuid),
 bowen_private.referral_award_new_registration(uuid,uuid,text,uuid),bowen_private.referral_on_confirm() from public,anon,authenticated,service_role;
revoke all on function public.bowen_signup_captcha_hook(jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_signup_captcha_hook(jsonb) to supabase_auth_admin;
revoke all on function public.bowen_referral_link(uuid),public.bowen_referral_preview(text),public.bowen_referral_proof(uuid,text),
 public.bowen_referral_attach_signup_ticket(text,text,text),public.bowen_referral_registration_status(uuid)
 from public,anon,authenticated,service_role;
grant execute on function public.bowen_referral_link(uuid),public.bowen_referral_preview(text),public.bowen_referral_proof(uuid,text),
 public.bowen_referral_attach_signup_ticket(text,text,text),public.bowen_referral_registration_status(uuid) to service_role;
commit;
