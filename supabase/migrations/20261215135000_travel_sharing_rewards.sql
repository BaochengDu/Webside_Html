begin;
set local lock_timeout='5s';

alter table bowen_private.travel_public_links add column save_quota integer check(save_quota between 1 and 10000);

create table bowen_private.travel_first_saves(
 trip_id uuid not null references bowen_private.travel_trips(id) on delete cascade,
 recipient uuid not null references public.profiles(id) on delete cascade,
 channel text not null check(channel in ('friend','code','link')),
 link_hash bytea,
 primary key(trip_id,recipient)
);
create index travel_first_saves_link on bowen_private.travel_first_saves(trip_id,link_hash) where link_hash is not null;
create table bowen_private.travel_friend_offers(
 trip_id uuid not null references bowen_private.travel_trips(id) on delete cascade,
 recipient uuid not null references public.profiles(id) on delete cascade,
 role text not null check(role in ('viewer','editor')),
 primary key(trip_id,recipient)
);
alter table bowen_private.travel_first_saves enable row level security;
alter table bowen_private.travel_friend_offers enable row level security;
revoke all on bowen_private.travel_first_saves,bowen_private.travel_friend_offers from public,anon,authenticated,service_role;

alter table bowen_private.travel_public_links add column referral_evidence uuid not null default gen_random_uuid();
alter table bowen_private.referral_config add column travel_code_enabled boolean not null default false;
create function bowen_private.referral_validate_travel_signup(p_token text)
returns table(inviter_id uuid,evidence uuid) language sql stable security definer set search_path='' as $$
 select t.owner_id,l.referral_evidence from bowen_private.travel_public_links l
 join bowen_private.travel_trips t on t.id=l.trip_id
 where length(p_token)=32 and p_token~'^[A-Za-z0-9_-]{32}$'
 and l.token_hash=sha256(convert_to(p_token,'UTF8')) and l.expires_at>now()
$$;
revoke all on function bowen_private.referral_validate_travel_signup(text) from public,anon,authenticated,service_role;

do $$
declare old_check text;
begin
 select pg_get_expr(conbin,conrelid) into strict old_check from pg_constraint
 where conrelid='bowen_private.credit_events'::regclass and conname='credit_events_kind_check';
 alter table bowen_private.credit_events drop constraint credit_events_kind_check;
 execute 'alter table bowen_private.credit_events add constraint credit_events_kind_check check (('||old_check||') or kind=''travel_share_save'') not valid';
end $$;

-- All entry points hold or take the trip lock before this private helper.
create function bowen_private.travel_accept(p_trip uuid,p_recipient uuid,p_role text,p_channel text,p_hash bytea,p_quota integer)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 owner_id uuid;
 member boolean;
 old_save boolean;
 reward_eligible boolean:=false;
 rewarded boolean:=false;
 outcome text;
 evidence_id uuid;
 created_dt timestamptz;
 charged boolean:=false;
begin
 select t.owner_id into owner_id from bowen_private.travel_trips t where t.id=p_trip for update;
 if owner_id is null or exists(select from bowen_private.dm_blocks bl where (bl.blocker,bl.blocked) in ((p_recipient,owner_id),(owner_id,p_recipient))) then return '{"status":"missing"}'; end if;
 if owner_id=p_recipient or exists(select from bowen_private.travel_members m where m.trip_id=p_trip and m.user_id=p_recipient) then
   return jsonb_build_object('status','ok','id',p_trip,'charged',false,'newcomer_reward',false);
 end if;
 select exists(select from bowen_private.travel_first_saves where trip_id=p_trip and recipient=p_recipient) into old_save;
 if not old_save and p_quota is not null and (select count(*) from bowen_private.travel_first_saves where trip_id=p_trip and link_hash=p_hash)>=p_quota
 then return '{"status":"quota"}'; end if;
 if not old_save then
  select exists(select 1 from public.memberships m where m.user_id=owner_id and m.revoked_at is null and m.active_from<=now() and m.expires_at>now()) into member;
  -- Lock in canonical order before charging or awarding. Credit amounts are integer hundredths.
  perform from bowen_private.credit_accounts a where a.user_id in (owner_id,p_recipient) order by a.user_id for update;
  if not member then
   update bowen_private.credit_accounts set balance=balance-20 where user_id=owner_id and balance>=20;
   if not found then return '{"status":"sharer_insufficient"}'; end if;
   insert into bowen_private.credit_events(user_id,delta,kind,note) values(owner_id,-20,'travel_share_save','行程首次保存');
   charged:=true;
  end if;
  insert into bowen_private.travel_first_saves values(p_trip,p_recipient,p_channel,p_hash);
  if p_channel='code' and coalesce((select travel_code_enabled from bowen_private.referral_config),false)
     and bowen_private.referral_verified(p_recipient) and bowen_private.referral_verified(owner_id) then
   select u.created_at into created_dt from auth.users u where u.id=p_recipient and u.created_at<=now() and u.created_at>now()-interval '120 hours';
   if created_dt is not null then
    evidence_id:=p_trip;
    insert into bowen_private.referral_signup_origins(new_user,channel,inviter_id,evidence,bound_at)
      values(p_recipient,'travel',owner_id,evidence_id,created_dt) on conflict(new_user) do nothing;
    reward_eligible:=found;
   end if;
  elsif p_channel='link' then
   select l.referral_evidence into evidence_id from bowen_private.travel_public_links l where l.trip_id=p_trip and l.token_hash=p_hash;
   reward_eligible:=evidence_id is not null;
  end if;
  if reward_eligible then
   outcome:=bowen_private.referral_award_new_registration(p_recipient,owner_id,'travel',evidence_id);
   if outcome='capacity' then raise exception using errcode='P0041',message='reward capacity'; end if;
   rewarded:=outcome='awarded';
  end if;
 end if;
 insert into bowen_private.travel_members(trip_id,user_id,role) values(p_trip,p_recipient,p_role) on conflict do nothing;
 return jsonb_build_object('status','ok','id',p_trip,'charged',charged,'newcomer_reward',rewarded);
exception when sqlstate 'P0041' then return '{"status":"reward_capacity"}';
end $$;
revoke all on function bowen_private.travel_accept(uuid,uuid,text,text,bytea,integer) from public,anon,authenticated,service_role;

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
 if op in ('join','code','share','save_friend') then
  insert into bowen_private.travel_budgets as u values(actor,case when op='save_friend' then 'join' else op end,hour_now,1)
   on conflict(user_id,kind) do update set bucket=excluded.bucket,n=case when u.bucket=excluded.bucket then least(u.n+1,1000) else 1 end
   returning u.n into n;
  if n>(case op when 'join' then 15 when 'save_friend' then 15 when 'code' then 30 else 40 end) then return limited; end if;
 end if;
 if op='join' then
  if coalesce(p->>'code','') !~ '^[0-9]{6}$' then return invalid; end if;
  select tr.* into trip from bowen_private.travel_invites i join bowen_private.travel_trips tr on tr.id=i.trip_id
    where i.code=p->>'code' and i.expires>clock_timestamp() for update of tr;
  if trip.id is null or exists(select from bowen_private.dm_blocks bl where (bl.blocker,bl.blocked) in ((actor,trip.owner_id),(trip.owner_id,actor))) then return missing; end if;
  -- The trip lock serializes redemptions against rotation; verify the code again.
  if not exists(select from bowen_private.travel_invites i where i.trip_id=trip.id and i.code=p->>'code' and i.expires>clock_timestamp()) then return missing; end if;
  return bowen_private.travel_accept(trip.id,actor,'viewer','code',null,null);
 end if;
 tid=(p->>'id')::uuid;
 if tid is null then return invalid; end if;
 if op='get' then select tr.* into trip from bowen_private.travel_trips tr where tr.id=tid;
 else select tr.* into trip from bowen_private.travel_trips tr where tr.id=tid for update; end if;
 if trip.id is null then return missing; end if;
 if op='save_friend' then
   select i.role into access_role from bowen_private.travel_friend_offers i
     where i.trip_id=tid and i.recipient=actor;
   if access_role is null then return missing; end if;
   return bowen_private.travel_accept(tid,actor,access_role,'friend',null,null);
 end if;
 if op='preview_friend' then
   if not exists(select from bowen_private.travel_friend_offers i where i.trip_id=tid and i.recipient=actor)
     or exists(select from bowen_private.dm_blocks bl where (bl.blocker,bl.blocked) in ((actor,trip.owner_id),(trip.owner_id,actor))) then return missing; end if;
   return ok||jsonb_build_object('id',tid,'title',trip.title,'start',trip.starts,'end',trip.ends);
 end if;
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
  if found then return ok; end if;
  update bowen_private.travel_friend_offers set role=p->>'role' where trip_id=tid and recipient=peer;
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
 insert into bowen_private.travel_friend_offers(trip_id,recipient,role)
  values(tid,peer,case when p->>'role'='editor' then 'editor' else 'viewer' end)
  on conflict(trip_id,recipient) do update set role='editor' where excluded.role='editor';
 if p->>'role'='editor' then
   update bowen_private.travel_members set role='editor' where trip_id=tid and user_id=peer;
 end if;
 return ok||jsonb_build_object('message',eid);
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow or numeric_value_out_of_range then
 return invalid;
end $$;
create function public.bowen_travel_link_create(p_id uuid,p_quota integer)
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
  if p_id is null or (p_quota is not null and p_quota not between 1 and 10000) then return '{"status":"invalid"}'; end if;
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
  insert into bowen_private.travel_public_links(trip_id,token_hash,expires_at,save_quota) values(p_id,sha256(convert_to(token,'UTF8')),deadline,p_quota)
    on conflict(trip_id) do update set token_hash=excluded.token_hash,expires_at=excluded.expires_at,save_quota=excluded.save_quota,referral_evidence=gen_random_uuid();
  return jsonb_build_object('status','ok','token',token,'expires_at',deadline);
end;
$$;

create or replace function public.bowen_travel_link_join(p_token text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid:=auth.uid();
  trip bowen_private.travel_trips;
  digest bytea;
  quota integer;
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
  select l.save_quota into quota from bowen_private.travel_public_links l
    where l.trip_id=trip.id and l.token_hash=digest and l.expires_at>clock_timestamp();
  if not found then return '{"status":"missing"}'; end if;
  return bowen_private.travel_accept(trip.id,actor,'viewer','link',digest,quota);
end;
$$;

create or replace function public.bowen_travel_link_create(p_id uuid)
returns jsonb language sql security definer set search_path='' as $$
 select public.bowen_travel_link_create(p_id,null::integer)
$$;
revoke all on function public.bowen_travel_link_create(uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.bowen_travel_link_create(uuid,integer) to authenticated;
commit;
