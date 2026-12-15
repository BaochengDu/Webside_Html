begin;

create table bowen_private.owner_membership_changes (
  request_id uuid primary key,
  actor uuid not null,
  target uuid not null,
  requested_mode text not null check(requested_mode in ('none','dated','permanent')),
  valid_through date,
  previous_membership jsonb,
  resulting_membership jsonb not null,
  created_at timestamptz not null default clock_timestamp(),
  check ((requested_mode = 'dated') = (valid_through is not null))
);
alter table bowen_private.owner_membership_changes enable row level security;
revoke all on table bowen_private.owner_membership_changes from public, anon, authenticated, service_role;

create function public.bowen_owner_membership_status(p_user uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare row public.memberships%rowtype;
begin
  perform bowen_private.require_owner();
  if not exists(select 1 from public.profiles where id=p_user) then
    return jsonb_build_object('status','not_found');
  end if;
  select * into row from public.memberships where user_id=p_user
    and revoked_at is null and active_from<=now() and expires_at>now();
  if not found then return jsonb_build_object('status','ok','mode','none','valid_through',null); end if;
  if row.expires_at='infinity'::timestamptz then
    return jsonb_build_object('status','ok','mode','permanent','valid_through',null);
  end if;
  return jsonb_build_object('status','ok','mode','dated','valid_through',
    to_char((row.expires_at-interval '1 microsecond') at time zone 'Asia/Shanghai','YYYY-MM-DD'));
end$$;

create function public.bowen_owner_set_membership(p_user uuid,p_mode text,p_valid_through text,p_request uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare caller uuid:=bowen_private.require_owner();
declare prior bowen_private.owner_membership_changes%rowtype;
declare before_row jsonb;
declare after_row jsonb;
declare valid_day date;
declare current_at timestamptz;
declare until_at timestamptz;
begin
  if p_user is null or p_request is null or p_mode is null or p_mode not in ('none','dated','permanent')
    or (p_mode='dated' and (p_valid_through is null or p_valid_through !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'))
    or (p_mode<>'dated' and p_valid_through is not null) then
    return jsonb_build_object('status','invalid');
  end if;
  if p_mode='dated' then
    begin
      valid_day:=p_valid_through::date;
    exception when datetime_field_overflow or invalid_datetime_format then
      return jsonb_build_object('status','invalid');
    end;
  end if;

  perform pg_advisory_xact_lock(hashtextextended(p_request::text,61215190000));
  select * into prior from bowen_private.owner_membership_changes where request_id=p_request;
  if found then
    if prior.actor<>caller or prior.target<>p_user or prior.requested_mode<>p_mode
       or prior.valid_through is distinct from valid_day then
      return jsonb_build_object('status','conflict');
    end if;
    return jsonb_build_object('status','replayed');
  end if;

  -- Serialize with other membership changes and account deletion.
  perform 1 from public.profiles where id=p_user for update;
  if not found then return jsonb_build_object('status','not_found'); end if;
  current_at:=clock_timestamp();
  if p_mode='dated' then
    if valid_day<(current_at at time zone 'Asia/Shanghai')::date or valid_day>'9999-12-30'::date then
      return jsonb_build_object('status','invalid');
    end if;
    until_at:=(valid_day+1)::timestamp at time zone 'Asia/Shanghai';
  end if;

  -- Reserve the row first so a late welcome gift cannot override a deliberate revocation.
  insert into public.memberships(user_id,active_from,expires_at,revoked_at)
    values(p_user,current_at,current_at+interval '1 second',current_at)
    on conflict(user_id) do nothing;
  if not found then
    select to_jsonb(m)-'user_id' into before_row from public.memberships m where user_id=p_user for update;
  end if;
  if p_mode='none' then
    update public.memberships set revoked_at=current_at where user_id=p_user;
  else
    update public.memberships set active_from=now(),expires_at=coalesce(until_at,'infinity'::timestamptz),revoked_at=null
      where user_id=p_user;
  end if;
  select to_jsonb(m)-'user_id' into after_row from public.memberships m where user_id=p_user;
  insert into bowen_private.owner_membership_changes(request_id,actor,target,requested_mode,valid_through,previous_membership,resulting_membership)
    values(p_request,caller,p_user,p_mode,valid_day,before_row,after_row);
  return jsonb_build_object('status','saved');
end$$;

revoke all on function public.bowen_owner_membership_status(uuid) from public,anon,authenticated,service_role;
revoke all on function public.bowen_owner_set_membership(uuid,text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.bowen_owner_membership_status(uuid) to authenticated;
grant execute on function public.bowen_owner_set_membership(uuid,text,text,uuid) to authenticated;
notify pgrst,'reload schema';
commit;
