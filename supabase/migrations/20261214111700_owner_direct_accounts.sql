begin;

-- Only service-authored app_metadata can mark a direct owner-created identity.
-- User-editable raw_user_meta_data is deliberately not consulted.
create table bowen_private.owner_created_accounts (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 created_by uuid not null,
 contact_email text check (contact_email is null or char_length(contact_email)<=254),
 created_at timestamptz not null default now()
);
revoke all on table bowen_private.owner_created_accounts from public,anon,authenticated;

-- The Auth Admin API inserts the identity, sets app_metadata and then confirms
-- the internal identifier, all in one transaction. The existing profile trigger
-- creates the initial profile on INSERT; the confirmation trigger sets its ID.
create or replace function bowen_private.grant_after_auth_confirm() returns trigger
language plpgsql security definer set search_path='' as $$
declare data jsonb:=new.raw_app_meta_data->'bowen_owner_create_v1';
declare actor uuid;
declare name text;
declare nick text;
declare contact text;
begin
 if new.email_confirmed_at is null then return new; end if;
 if data is null then
  if new.email like '%@accounts.invalid' then
    raise check_violation using message='reserved account identifier';
  end if;
  perform bowen_private.grant_verified_welcome(new.id,new.created_at);
  return new;
 end if;
 if exists(select 1 from bowen_private.owner_created_accounts a where a.user_id=new.id) then return new; end if;
 if jsonb_typeof(data) is distinct from 'object'
    or coalesce(data->>'actor','') !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
    or coalesce(new.email,'') !~ '^owner-[0-9a-f]{32}@accounts[.]invalid$' then
   raise check_violation using message='invalid managed account identity';
 end if;
 actor:=(data->>'actor')::uuid;
 name:=data->>'username';
 nick:=btrim(data->>'nickname');
 contact:=nullif(btrim(data->>'contact_email'),'');
 perform 1 from public.profiles where id=actor and role='owner' for share;
 if not found then raise insufficient_privilege using message='owner access only'; end if;
 if name is null or name !~ '^[a-z0-9_]{3,32}$'
    or char_length(coalesce(nick,'')) not between 1 and 40
    or char_length(contact)>254 then
   raise check_violation using message='invalid managed account profile';
 end if;
 update public.profiles set username=name,nickname=nick where id=new.id and username is null and role='user';
 if not found then raise check_violation using message='invalid managed account profile'; end if;
 insert into bowen_private.owner_created_accounts(user_id,created_by,contact_email) values(new.id,actor,contact);
 insert into bowen_private.credit_accounts(user_id,balance) values(new.id,0) on conflict do nothing;
 return new;
end$$;

create function public.bowen_owner_create_ready(p_username text) returns text
language plpgsql stable security definer set search_path='' as $ready$
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role='owner') then return 'denied'; end if;
 if p_username is null or p_username !~ '^[a-z0-9_]{3,32}$' then return 'invalid'; end if;
 if exists(select 1 from public.profiles where username=p_username) then return 'taken'; end if;
 return 'ready';
end$ready$;
revoke all on function public.bowen_owner_create_ready(text) from public,anon,authenticated,service_role;
grant execute on function public.bowen_owner_create_ready(text) to authenticated;

commit;

