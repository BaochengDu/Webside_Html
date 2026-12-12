begin;
set local lock_timeout='5s';
set local statement_timeout='45s';

create table bowen_private.travel_public_links(
  trip_id uuid primary key references bowen_private.travel_trips(id) on delete cascade,
  token_hash bytea not null unique check(octet_length(token_hash)=32),
  expires_at timestamptz not null
);
alter table bowen_private.travel_public_links enable row level security;
revoke all on bowen_private.travel_public_links from public,anon,authenticated,service_role;

create function public.bowen_travel_link_create(p_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid:=auth.uid();
  seed_a bytea;
  seed_b bytea;
  token text;
  deadline timestamptz;
  hour_now timestamptz:=date_trunc('hour',clock_timestamp());
  n integer;
begin
  if actor is null or not exists(select from auth.users u join public.profiles p on p.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and p.username is not null) then
    return '{"status":"login"}';
  end if;
  if p_id is null then return '{"status":"invalid"}'; end if;
  -- Reuse the code-issuance budget and the existing budget-before-trip lock order.
  insert into bowen_private.travel_budgets as b values(actor,'code',hour_now,1)
    on conflict(user_id,kind) do update set bucket=excluded.bucket,n=case when b.bucket=excluded.bucket then least(b.n+1,1000) else 1 end
    returning b.n into n;
  if n>30 then return '{"status":"limited"}'; end if;

  perform from bowen_private.travel_trips t where t.id=p_id and t.owner_id=actor for update;
  if not found then return '{"status":"missing"}'; end if;
  -- Two cryptographically random v4 UUIDs without their version/variant bytes:
  -- bytes 1-6 and 11-16 of each give exactly 24 independently random bytes.
  seed_a:=uuid_send(gen_random_uuid()); seed_b:=uuid_send(gen_random_uuid());
  token:=translate(encode(substring(seed_a from 1 for 6)||substring(seed_a from 11 for 6)
    ||substring(seed_b from 1 for 6)||substring(seed_b from 11 for 6),'base64'),'+/','-_');
  deadline:=clock_timestamp()+interval '168 hours';
  insert into bowen_private.travel_public_links values(p_id,sha256(convert_to(token,'UTF8')),deadline)
    on conflict(trip_id) do update set token_hash=excluded.token_hash,expires_at=excluded.expires_at;
  return jsonb_build_object('status','ok','token',token,'expires_at',deadline);
end;
$$;

create function public.bowen_travel_link_read(p_token text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
  if coalesce(octet_length(p_token),0)<>32 or p_token !~ '^[A-Za-z0-9_-]{32}$' then
    return '{"status":"missing"}';
  end if;
  select jsonb_build_object('status','ok','id',t.id,'title',t.title,'start',t.starts,'end',t.ends,
    'events',coalesce((
      select jsonb_agg(to_jsonb(e) order by e.day,e.at,e.id) from (
        select ev.id,ev.day,to_char(ev.at,'HH24:MI') as at,ev.place,ev.map,ev.note
        from bowen_private.travel_events ev where ev.trip_id=t.id order by ev.day,ev.at,ev.id limit 300
      ) e
    ),'[]'::jsonb))
    into result
  from bowen_private.travel_public_links l join bowen_private.travel_trips t on t.id=l.trip_id
  where l.token_hash=sha256(convert_to(p_token,'UTF8')) and l.expires_at>clock_timestamp();
  return coalesce(result,'{"status":"missing"}'::jsonb);
end;
$$;

create function public.bowen_travel_link_join(p_token text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid:=auth.uid();
  trip bowen_private.travel_trips;
  digest bytea;
  hour_now timestamptz:=date_trunc('hour',clock_timestamp());
  n integer;
begin
  if actor is null or not exists(select from auth.users u join public.profiles p on p.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and p.username is not null) then
    return '{"status":"login"}';
  end if;
  insert into bowen_private.travel_budgets as b values(actor,'join',hour_now,1)
    on conflict(user_id,kind) do update set bucket=excluded.bucket,n=case when b.bucket=excluded.bucket then least(b.n+1,1000) else 1 end
    returning b.n into n;
  if n>15 then return '{"status":"limited"}'; end if;
  if coalesce(octet_length(p_token),0)<>32 or p_token !~ '^[A-Za-z0-9_-]{32}$' then
    return '{"status":"missing"}';
  end if;
  digest:=sha256(convert_to(p_token,'UTF8'));
  select t.* into trip from bowen_private.travel_public_links l join bowen_private.travel_trips t on t.id=l.trip_id
    where l.token_hash=digest and l.expires_at>clock_timestamp() for update of t;
  if trip.id is null then return '{"status":"missing"}'; end if;
  -- Recheck under the trip lock after a possible concurrent rotation/delete.
  if not exists(select from bowen_private.travel_public_links l where l.trip_id=trip.id and l.token_hash=digest and l.expires_at>clock_timestamp())
    or exists(select from bowen_private.dm_blocks b where (b.blocker,b.blocked) in ((actor,trip.owner_id),(trip.owner_id,actor))) then
    return '{"status":"missing"}';
  end if;
  if trip.owner_id<>actor then
    if (select count(*) from bowen_private.travel_members where trip_id=trip.id)>=50
      and not exists(select from bowen_private.travel_members where trip_id=trip.id and user_id=actor) then
      return '{"status":"limited"}';
    end if;
    insert into bowen_private.travel_members values(trip.id,actor,'viewer') on conflict do nothing;
  end if;
  return jsonb_build_object('status','ok','id',trip.id);
end;
$$;

revoke all on function public.bowen_travel_link_create(uuid),public.bowen_travel_link_read(text),public.bowen_travel_link_join(text) from public,anon,authenticated,service_role;
grant execute on function public.bowen_travel_link_create(uuid),public.bowen_travel_link_join(text) to authenticated;
grant execute on function public.bowen_travel_link_read(text) to anon;
commit;
