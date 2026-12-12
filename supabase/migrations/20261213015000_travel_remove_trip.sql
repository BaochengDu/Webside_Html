begin;
set local lock_timeout='5s';
set local statement_timeout='45s';

-- Additive: the existing travel RPC, older clients, and DM rows are unchanged.
create function public.bowen_travel_remove_trip(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare actor uuid := auth.uid();
begin
  if actor is null or not exists(
    select 1 from auth.users u join public.profiles p on p.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and p.username is not null
  ) then
    return jsonb_build_object('status','login');
  end if;
  if p_id is null then
    return jsonb_build_object('status','invalid');
  end if;

  -- Authorization and mutation are in a single statement. The existing
  -- foreign keys cascade to this trip's members, events and invite only.
  delete from bowen_private.travel_trips where id=p_id and owner_id=actor;
  if not found then
    -- Don't reveal whether a trip belonging to someone else exists.
    return jsonb_build_object('status','missing');
  end if;
  return jsonb_build_object('status','ok');
end;
$$;

revoke all on function public.bowen_travel_remove_trip(uuid) from public,anon,authenticated,service_role;
grant execute on function public.bowen_travel_remove_trip(uuid) to authenticated;
commit;
