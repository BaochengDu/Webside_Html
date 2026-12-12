begin;
set local lock_timeout='5s';
set local statement_timeout='45s';

create table bowen_private.travel_trips(
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references public.profiles(id) on delete cascade,
 title text not null check(char_length(title) between 1 and 60),
 starts date not null, ends date not null check(ends-starts between 0 and 89)
);
create index travel_owner on bowen_private.travel_trips(owner_id,starts desc,id);
create table bowen_private.travel_members(
 trip_id uuid not null references bowen_private.travel_trips(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 role text not null check(role in ('viewer','editor')),
 primary key(trip_id,user_id)
);
create index travel_members_user on bowen_private.travel_members(user_id,trip_id);
create table bowen_private.travel_events(
 id uuid primary key default gen_random_uuid(),
 trip_id uuid not null references bowen_private.travel_trips(id) on delete cascade,
 day date not null, at time(0) not null, place text not null check(char_length(place) between 1 and 100),
 map text not null default '' check(char_length(map)<=2048),
 note text not null default '' check(char_length(note)<=500),
 rev int not null default 1
);
create index travel_events_order on bowen_private.travel_events(trip_id,day,at,id);
create table bowen_private.travel_invites(
 trip_id uuid primary key references bowen_private.travel_trips(id) on delete cascade,
 code text not null unique check(code ~ '^[0-9]{6}$'), expires timestamptz not null
);
create table bowen_private.travel_budgets(
 user_id uuid not null references public.profiles(id) on delete cascade,
 kind text not null check(kind in ('join','code','share')),
 bucket timestamptz not null, n integer not null, primary key(user_id,kind)
);
alter table bowen_private.travel_trips enable row level security;
alter table bowen_private.travel_members enable row level security;
alter table bowen_private.travel_events enable row level security;
alter table bowen_private.travel_invites enable row level security;
alter table bowen_private.travel_budgets enable row level security;
revoke all on bowen_private.travel_trips,bowen_private.travel_members,bowen_private.travel_events,bowen_private.travel_invites,bowen_private.travel_budgets from public,anon,authenticated,service_role;

create or replace function public.bowen_travel_op(op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 actor uuid:=auth.uid(); tid uuid; eid uuid; peer uuid; room uuid;
 trip bowen_private.travel_trips; t bowen_private.dm_threads; items jsonb;
 access_role text; title_input text; place_input text; map_input text; note_input text;
 a date; b date; when_at time(0); version int; tries int; invite text; old_code text;
 n integer; hour_now timestamptz:=date_trunc('hour',clock_timestamp()); sent jsonb;
 ok constant jsonb:='{"status":"ok"}';
 invalid constant jsonb:='{"status":"invalid"}';
 denied constant jsonb:='{"status":"denied"}';
 missing constant jsonb:='{"status":"missing"}';
 limited constant jsonb:='{"status":"limited"}';
 conflict constant jsonb:='{"status":"conflict"}';
begin
 if actor is null or not exists(select from auth.users u join public.profiles pr on pr.id=u.id
   where u.id=actor and u.email_confirmed_at is not null and pr.username is not null)
 then return '{"status":"login"}'; end if;
 if jsonb_typeof(p) is distinct from 'object' or pg_column_size(p)>12000 or op is null then return invalid; end if;
 if op='list' then
  select coalesce(jsonb_agg(to_jsonb(x) order by x.start desc,x.id),'[]'::jsonb) into items from (
   select tr.id,tr.title,tr.starts as start,tr.ends as end,case when tr.owner_id=actor then 'owner' else m.role end as role
   from bowen_private.travel_trips tr
   left join bowen_private.travel_members m on m.trip_id=tr.id and m.user_id=actor
   where tr.owner_id=actor or (m.user_id=actor and not exists(select from bowen_private.dm_blocks bl
    where (bl.blocker,bl.blocked) in ((actor,tr.owner_id),(tr.owner_id,actor))))
   order by tr.starts desc,tr.id limit 150
  ) x;
  return ok||jsonb_build_object('items',items);
 end if;
 if op='create' then
  title_input=btrim(p->>'title');a=(p->>'start')::date;b=(p->>'end')::date;
  if coalesce(char_length(title_input),0) not between 1 and 60 or a is null or b is null or not isfinite(a) or not isfinite(b) or b-a not between 0 and 89 then return invalid; end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,771210));
  if (select count(*) from bowen_private.travel_trips where owner_id=actor)>=100 then return limited; end if;
  insert into bowen_private.travel_trips(owner_id,title,starts,ends) values(actor,title_input,a,b) returning id into tid;
  return ok||jsonb_build_object('id',tid);
 end if;
 if op in ('join','code','share') then
  insert into bowen_private.travel_budgets as u values(actor,op,hour_now,1)
   on conflict(user_id,kind) do update set bucket=excluded.bucket,n=case when u.bucket=excluded.bucket then least(u.n+1,1000) else 1 end
   returning u.n into n;
  if n>(case op when 'join' then 15 when 'code' then 30 else 40 end) then return limited; end if;
 end if;
 if op='join' then
  if coalesce(p->>'code','') !~ '^[0-9]{6}$' then return invalid; end if;
  select tr.* into trip from bowen_private.travel_invites i join bowen_private.travel_trips tr on tr.id=i.trip_id
    where i.code=p->>'code' and i.expires>clock_timestamp() for update of tr;
  if trip.id is null or exists(select from bowen_private.dm_blocks bl where (bl.blocker,bl.blocked) in ((actor,trip.owner_id),(trip.owner_id,actor))) then return missing; end if;
  -- The trip lock serializes redemptions against rotation; verify the code again.
  if not exists(select from bowen_private.travel_invites i where i.trip_id=trip.id and i.code=p->>'code' and i.expires>clock_timestamp()) then return missing; end if;
  if trip.owner_id<>actor then
   if (select count(*) from bowen_private.travel_members where trip_id=trip.id)>=50
     and not exists(select from bowen_private.travel_members where trip_id=trip.id and user_id=actor) then return limited; end if;
   insert into bowen_private.travel_members values(trip.id,actor,'viewer') on conflict do nothing;
  end if;
  return ok||jsonb_build_object('id',trip.id);
 end if;
 tid=(p->>'id')::uuid;
 if tid is null then return invalid; end if;
 if op='get' then select tr.* into trip from bowen_private.travel_trips tr where tr.id=tid;
 else select tr.* into trip from bowen_private.travel_trips tr where tr.id=tid for update; end if;
 if trip.id is null then return missing; end if;
 if trip.owner_id=actor then access_role='owner';
 else
  select m.role into access_role from bowen_private.travel_members m where m.trip_id=tid and m.user_id=actor;
  if access_role is null or exists(select from bowen_private.dm_blocks bl where (bl.blocker,bl.blocked) in ((actor,trip.owner_id),(trip.owner_id,actor))) then return missing; end if;
 end if;
 if op='get' then
  select coalesce(jsonb_agg(to_jsonb(x) order by x.day,x.at,x.id),'[]'::jsonb) into items from (
   select e.id,e.day,to_char(e.at,'HH24:MI') as at,e.place,e.map,e.note,e.rev
   from bowen_private.travel_events e where e.trip_id=tid order by e.day,e.at,e.id limit 300) x;
  return ok||jsonb_build_object('id',tid,'title',trip.title,'start',trip.starts,'end',trip.ends,'role',access_role,'events',items,
   'members',case when access_role='owner' then coalesce((
     select jsonb_object_agg(pr.username,m.role) from bowen_private.travel_members m join public.profiles pr on pr.id=m.user_id
      where m.trip_id=tid and pr.username is not null),'{}'::jsonb) else '{}'::jsonb end);
 end if;
 if op in ('save','delete') then
  if access_role not in ('owner','editor') then return denied; end if;
  eid=(p->>'event')::uuid;version=(p->>'rev')::int;
  if op='delete' then
   delete from bowen_private.travel_events where id=eid and trip_id=tid and rev=version;
   if not found then return conflict; end if;
   return ok;
  end if;
  a=(p->>'day')::date;
  if a is null or a not between trip.starts and trip.ends or coalesce(p->>'at','') !~ '^(0[0-9]|1[0-9]|2[0-3]):[0-5][0-9]$' then return invalid; end if;
  when_at=(p->>'at')::time;
  place_input=btrim(p->>'place');map_input=coalesce(btrim(p->>'map'),'');note_input=coalesce(btrim(p->>'note'),'');
  if coalesce(char_length(place_input),0) not between 1 and 100 or char_length(note_input)>500 or char_length(map_input)>2048 then return invalid; end if;
  if map_input<>'' and map_input !~* '^https://([a-z0-9-]+\.)*((amap|gaode)\.com|map(s)?\.baidu\.com|j\.map\.baidu\.com|lbsyun\.baidu\.com|map(api)?\.qq\.com|maps\.apple\.com|maps\.app\.goo\.gl|maps\.google\.com)(/[^[:space:]\\]*)?$'
    and map_input !~* '^https://(www\.)?google\.com/maps(/[^[:space:]\\]*)?$' then return invalid; end if;
  if eid is null then
   if (select count(*) from bowen_private.travel_events where trip_id=tid)>=300 then return limited; end if;
   insert into bowen_private.travel_events(trip_id,day,at,place,map,note) values(tid,a,when_at,place_input,map_input,note_input) returning id into eid;
  else
   update bowen_private.travel_events set day=a,at=when_at,place=place_input,map=map_input,note=note_input,rev=rev+1
   where id=eid and trip_id=tid and rev=version;
   if not found then return conflict; end if;
  end if;
  return ok||jsonb_build_object('id',eid);
 end if;
 if access_role<>'owner' then return denied; end if;
 if op='code' then
  select i.code into old_code from bowen_private.travel_invites i where i.trip_id=tid;
  for tries in 1..40 loop
   invite=lpad((('x'||substr(replace(gen_random_uuid()::text,'-',''),1,8))::bit(32)::bigint % 1000000)::int::text,6,'0');
   if invite is distinct from old_code then
    begin
      insert into bowen_private.travel_invites values(tid,invite,clock_timestamp()+interval '24 hours')
       on conflict (trip_id) do update set code=excluded.code,expires=excluded.expires;
      return ok||jsonb_build_object('code',invite);
    exception when unique_violation then null;
    end;
   end if;
  end loop;
  return limited;
 end if;
 if op not in ('share','role') or coalesce(p->>'recipient','') !~ '^[a-z0-9_]{3,32}$' then return invalid; end if;
 select pr.id into peer from public.profiles pr where pr.username=p->>'recipient';
 if peer is null or peer=actor or exists(select from bowen_private.dm_blocks bl where (bl.blocker,bl.blocked) in ((actor,peer),(peer,actor))) then return denied; end if;
 if op='role' then
  if coalesce(p->>'role','') not in ('viewer','editor') then return invalid; end if;
  update bowen_private.travel_members set role=p->>'role' where trip_id=tid and user_id=peer;
  if not found then return missing; end if;
  return ok;
 end if;
 if (select count(*) from bowen_private.travel_members where trip_id=tid)>=50
  and not exists(select from bowen_private.travel_members where trip_id=tid and user_id=peer) then return limited; end if;
 room=(p->>'thread')::uuid;
 select th.* into t from bowen_private.dm_threads th where th.id=room and th.status='accepted'
   and actor in (th.first_user,th.second_user) and peer in(th.first_user,th.second_user);
 if t.id is null then return denied; end if;
 eid=(p->>'message')::uuid;
 if eid is null then return invalid; end if;
 sent=public.bowen_direct_message_actions('send',jsonb_build_object('id',room,'message',eid,'body','[[trip:'||tid::text||']]'));
 if sent->>'status' is distinct from 'ok' then return coalesce(sent,denied); end if;
 insert into bowen_private.travel_members values(tid,peer,'viewer') on conflict do nothing;
 return ok||jsonb_build_object('message',eid);
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow or numeric_value_out_of_range then
 return invalid;
end $$;
revoke all on function public.bowen_travel_op(text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_travel_op(text,jsonb) to authenticated;
commit;
