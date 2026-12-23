begin;
-- Preserve normal registration captcha and referral rules. Direct creation
-- gets a username-checked, short-lived, address-bound one-use proof.
alter table bowen_signup_private.tickets add column if not exists owner_email text;
create or replace function public.bowen_owner_create_ticket(p_username text,p_email text,p_digest text)
returns text language plpgsql security definer set search_path='' as $$
declare caller uuid:=auth.uid();
begin
 if not exists(select 1 from public.profiles where id=caller and role='owner') then return 'denied'; end if;
 if p_username is null or p_username !~ '^[a-z0-9_]{3,32}$'
 or p_email is null or p_email !~ '^owner-[0-9a-f]{32}@accounts[.]invalid$'
 or p_digest is null or p_digest !~ '^[0-9a-f]{64}$' then return 'invalid'; end if;
 if exists(select 1 from public.profiles where username=p_username) then return 'taken'; end if;
 delete from bowen_signup_private.tickets where issued<now()-interval '2 minutes';
 insert into bowen_signup_private.tickets(digest,owner_email) values(p_digest,p_email);
 return 'ready';
end$$;
revoke all on function public.bowen_owner_create_ticket(text,text,text) from public,anon,authenticated,service_role;
grant execute on function public.bowen_owner_create_ticket(text,text,text) to authenticated;

create or replace function public.bowen_signup_captcha_hook(event jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare proof text := event#>>'{user,user_metadata,bowen_signup_ticket}';
declare subject text := event#>>'{user,id}';
declare src bowen_signup_private.tickets%rowtype;
begin
 if proof is not null and proof~'^[a-f0-9]{64}$' then
  delete from bowen_signup_private.tickets
   where digest=pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(proof,'UTF8')),'hex') and issued>now()-interval '2 minutes'
     and (owner_email is null or owner_email=lower(coalesce(event#>>'{user,email}','')))
   returning * into src;
  if found then
   -- A managed ticket is bound to a random reserved internal address. No referral origin.
   if src.owner_email is not null then return '{}'::jsonb; end if;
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

revoke all on function public.bowen_signup_captcha_hook(jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_signup_captcha_hook(jsonb) to supabase_auth_admin;

-- The staff list intentionally contains no email. Only the existing owner
-- detail RPC returns one target's address. Synthetic managed login identifiers
-- are never exposed as registration emails.
create or replace function public.bowen_owner_account_details(p_user uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 perform bowen_private.require_owner();
 return coalesce((select jsonb_build_object('status','ok','managed',m.user_id is not null,
   'contact_email',m.contact_email,'password_reset_allowed',p.role<>'owner',
   'registration_email',case when lower(coalesce(u.email,'')) like '%@accounts.invalid' then null else u.email end,
   'registration_email_confirmed',coalesce(u.email_confirmed_at is not null and lower(u.email) not like '%@accounts.invalid',false),
   'registration_email_change_allowed',p.role<>'owner' and u.email is not null and exists(
     select 1 from auth.identities i where i.user_id=p.id and i.provider='email'))
   from public.profiles p join auth.users u on u.id=p.id
   left join bowen_private.owner_created_accounts m on m.user_id=p.id
   where p.id=p_user),jsonb_build_object('status','not_found'));
end$$;
revoke all on function public.bowen_owner_account_details(uuid) from public,anon,authenticated,service_role;
grant execute on function public.bowen_owner_account_details(uuid) to authenticated;

-- Compare the last visible address and typed account ID before the server
-- calls the official Auth Admin API. Non-owner and the owner account are denied.
create or replace function public.bowen_owner_email_change_ready(p_user uuid,p_expected text,p_email text,p_confirm text) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare caller uuid:=bowen_private.require_owner();
declare current_email text;
declare target_name text;
declare target_role text;
begin
 select case when lower(coalesce(u.email,'')) like '%@accounts.invalid' then null else lower(u.email) end,
   p.username,p.role into current_email,target_name,target_role
 from public.profiles p join auth.users u on u.id=p.id where p.id=p_user;
 if not found then return jsonb_build_object('status','not_found'); end if;
 if p_user=caller or target_role='owner' or not exists(select 1 from auth.identities i where i.user_id=p_user and i.provider='email') then
   return jsonb_build_object('status','protected'); end if;
 if p_confirm is distinct from coalesce(target_name,p_user::text) then return jsonb_build_object('status','confirmation_required'); end if;
 if p_email is null or char_length(p_email)>254 or p_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
 or lower(p_email) like '%@accounts.invalid' then return jsonb_build_object('status','invalid'); end if;
 if current_email is distinct from lower(p_expected) then return jsonb_build_object('status','conflict'); end if;
 if current_email=lower(p_email) then return jsonb_build_object('status','unchanged'); end if;
 if exists(select 1 from auth.users u where u.id<>p_user and lower(u.email)=lower(p_email)) then return jsonb_build_object('status','email_taken'); end if;
 return jsonb_build_object('status','ready');
end$$;
create or replace function public.bowen_owner_email_change_audit(p_user uuid,p_email text) returns boolean
language plpgsql security definer set search_path='' as $$
declare caller uuid:=bowen_private.require_owner();
begin
 if p_user=caller or not exists(select 1 from public.profiles p join auth.users u on u.id=p.id where p.id=p_user and p.role<>'owner' and lower(u.email)=lower(p_email)) then return false; end if;
 insert into bowen_private.owner_account_changes(actor,target,kind,reason)
 values(caller,p_user,'profile_edit','registration_email_change');
 return true;
end$$;
revoke all on function public.bowen_owner_email_change_ready(uuid,text,text,text),public.bowen_owner_email_change_audit(uuid,text)
 from public,anon,authenticated,service_role;
grant execute on function public.bowen_owner_email_change_ready(uuid,text,text,text),public.bowen_owner_email_change_audit(uuid,text) to authenticated;
commit;
