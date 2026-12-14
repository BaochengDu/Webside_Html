begin;
alter table bowen_private.owner_created_accounts enable row level security;

create table bowen_private.owner_account_changes(
  request_id uuid primary key default gen_random_uuid(),
  actor uuid not null,
  target uuid not null,
  kind text not null check(kind in ('balance_delta','profile_edit','delete')),
  delta bigint,
  balance_after bigint,
  reason text,
  created_at timestamptz not null default clock_timestamp()
);
alter table bowen_private.owner_account_changes enable row level security;
revoke all on bowen_private.owner_account_changes from public,anon,authenticated,service_role;

create function bowen_private.require_owner() returns uuid
language plpgsql stable security definer set search_path='' as $$
declare caller uuid:=auth.uid();
begin
 if not exists(select 1 from public.profiles where id=caller and role='owner') then
   raise insufficient_privilege using message='owner access only';
 end if;
 return caller;
end$$;
revoke all on function bowen_private.require_owner() from public,anon,authenticated,service_role;

create function public.bowen_owner_account_details(p_user uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 perform bowen_private.require_owner();
 return coalesce((select jsonb_build_object('status','ok','managed',m.user_id is not null,
   'contact_email',m.contact_email,'password_reset_allowed',p.role<>'owner')
   from public.profiles p left join bowen_private.owner_created_accounts m on m.user_id=p.id
   where p.id=p_user),jsonb_build_object('status','not_found'));
end$$;

create function public.bowen_owner_edit_account(p_user uuid,p_nickname text,p_email text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare caller uuid:=bowen_private.require_owner();
begin
 if length(btrim(coalesce(p_nickname,''))) not between 1 and 40
   or (p_email is not null and (length(p_email)>254 or (p_email<>'' and p_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'))) then
  return jsonb_build_object('status','invalid');
 end if;
 perform 1 from public.profiles where id=p_user for update;
 if not found then return jsonb_build_object('status','not_found'); end if;
 if p_email is not null then
   update bowen_private.owner_created_accounts set contact_email=nullif(p_email,'') where user_id=p_user;
   if not found then return jsonb_build_object('status','email_protected'); end if;
 end if;
 update public.profiles set nickname=btrim(p_nickname) where id=p_user;
 insert into bowen_private.owner_account_changes(actor,target,kind) values(caller,p_user,'profile_edit');
 return jsonb_build_object('status','saved');
end$$;

create function public.bowen_owner_credit_delta(p_user uuid,p_delta bigint,p_reason text,p_request uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare caller uuid:=bowen_private.require_owner();
declare prior bigint;
declare previous bowen_private.owner_account_changes;
declare after_balance bigint;
declare reason_clean text:=btrim(p_reason);
begin
 if p_user is null or p_request is null or p_delta is null or p_delta=0
 or p_delta not between -1000000000000 and 1000000000000
 or length(coalesce(reason_clean,'')) not between 1 and 120 then
   return jsonb_build_object('status','invalid');
 end if;
 select balance into prior from bowen_private.credit_accounts where user_id=p_user for update;
 if not found then return jsonb_build_object('status','unverified'); end if;
 -- A wallet lock also serializes this adjustment with spending, transfers and subscriptions.
 perform pg_advisory_xact_lock(hashtextextended(p_request::text,57131));
 select * into previous from bowen_private.owner_account_changes where request_id=p_request;
 if found then
   if previous.kind<>'balance_delta' or previous.actor<>caller or previous.target<>p_user
      or previous.delta<>p_delta or previous.reason<>reason_clean then return jsonb_build_object('status','conflict'); end if;
   return jsonb_build_object('status','replayed','balance_cents',previous.balance_after);
 end if;
 after_balance:=prior+p_delta;
 if after_balance<0 then return jsonb_build_object('status','insufficient'); end if;
 if after_balance>1000000000000 then return jsonb_build_object('status','limit'); end if;
 begin
   update bowen_private.credit_accounts set balance=after_balance where user_id=p_user;
 exception when numeric_value_out_of_range then return jsonb_build_object('status','limit');
 end;
 insert into bowen_private.credit_events(user_id,delta,kind,actor,note,delta_quanta)
 values(p_user,p_delta,'owner_set',caller,reason_clean,p_delta::numeric*360000000000);
 insert into bowen_private.owner_account_changes(request_id,actor,target,kind,delta,balance_after,reason)
 values(p_request,caller,p_user,'balance_delta',p_delta,after_balance,reason_clean);
 return jsonb_build_object('status','adjusted','balance_cents',after_balance);
end$$;

create function public.bowen_owner_delete_account(p_user uuid,p_confirm text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare caller uuid:=bowen_private.require_owner();
declare profile public.profiles;
declare wallet bowen_private.credit_accounts;
declare edge record;
declare has_rows boolean;
begin
 if p_user=caller then return jsonb_build_object('status','protected'); end if;
 perform 1 from auth.users where id=p_user for update;
 if not found then return jsonb_build_object('status','not_found'); end if;
 select * into profile from public.profiles where id=p_user for update;
 if not found then return jsonb_build_object('status','not_found'); end if;
 if profile.role='owner' then return jsonb_build_object('status','protected'); end if;
 if p_confirm is distinct from coalesce(profile.username,profile.id::text) then
   return jsonb_build_object('status','confirmation_required');
 end if;
 select * into wallet from bowen_private.credit_accounts where user_id=p_user for update;
 if exists(select 1 from bowen_private.credit_events where user_id=p_user and kind<>'welcome')
 or coalesce(wallet.tool_fraction_quanta,0)<>0
 or (coalesce(wallet.balance,0)<>0 and not (
    wallet.balance=10000 and (select count(*) from bowen_private.credit_events where user_id=p_user and kind='welcome' and delta=10000)=1))
 then return jsonb_build_object('status','financial_records'); end if;
 -- Fail closed for shared data and future foreign keys. Only disposable setup rows may cascade.
 for edge in
   select c.conrelid::regclass relation, a.attname, cardinality(c.conkey) key_count
   from pg_catalog.pg_constraint c
   join pg_catalog.pg_attribute a on a.attrelid=c.conrelid and a.attnum=c.conkey[1]
   where c.contype='f' and c.confrelid in ('public.profiles'::regclass,'bowen_private.credit_accounts'::regclass)
     and c.conrelid not in ('public.memberships'::regclass,'bowen_private.credit_accounts'::regclass,
                           'bowen_private.credit_events'::regclass,'bowen_private.owner_created_accounts'::regclass)
 loop
   if edge.key_count<>1 then return jsonb_build_object('status','linked_records'); end if;
   execute format('select exists(select 1 from %s where %I=$1)',edge.relation,edge.attname) into has_rows using p_user;
   if has_rows then return jsonb_build_object('status','linked_records'); end if;
 end loop;
 if exists(select 1 from storage.objects o where
   (o.bucket_id='bowen-user-avatars' and o.name=p_user::text||'.jpg')
   or coalesce(to_jsonb(o)->>'owner_id',to_jsonb(o)->>'owner')=p_user::text)
 then return jsonb_build_object('status','linked_records'); end if;
 begin
   delete from auth.users where id=p_user;
 exception when foreign_key_violation then return jsonb_build_object('status','linked_records');
 end;
 insert into bowen_private.owner_account_changes(actor,target,kind) values(caller,p_user,'delete');
 return jsonb_build_object('status','deleted');
end$$;

revoke all on function public.bowen_owner_account_details(uuid),
 public.bowen_owner_edit_account(uuid,text,text),public.bowen_owner_credit_delta(uuid,bigint,text,uuid),
 public.bowen_owner_delete_account(uuid,text) from public,anon,authenticated,service_role;
grant execute on function public.bowen_owner_account_details(uuid),
 public.bowen_owner_edit_account(uuid,text,text),public.bowen_owner_credit_delta(uuid,bigint,text,uuid),
 public.bowen_owner_delete_account(uuid,text) to authenticated;
revoke execute on function public.bowen_owner_set_balance(uuid,bigint,text) from authenticated;
commit;
