-- Additive v2. Only the server gateway can access photo RPCs. V1 stays intact.
begin;
create table bowen_private.dm_photo_v2_config(
 singleton boolean primary key default true check(singleton),
 enabled boolean not null default false
);
insert into bowen_private.dm_photo_v2_config default values;

create table bowen_private.dm_photo_v2(
 attachment uuid primary key references bowen_private.dm_messages(id) on delete cascade,
 thread_id uuid not null references bowen_private.dm_threads(id) on delete cascade,
 sender_id uuid not null references public.profiles(id) on delete cascade,
 recipient_id uuid not null references public.profiles(id) on delete cascade,
 jpg bytea not null check(octet_length(jpg) between 64 and 1048576),
 input_hash bytea not null check(octet_length(input_hash)=32),
 created_at timestamptz not null,
 expires_at timestamptz not null,
 check(sender_id<>recipient_id),
 check(expires_at=created_at+interval '24 hours')
);
create index dm_photo_v2_exp on bowen_private.dm_photo_v2(expires_at,attachment);
alter table bowen_private.dm_photo_v2_config enable row level security;
alter table bowen_private.dm_photo_v2 enable row level security;
revoke all on bowen_private.dm_photo_v2_config,bowen_private.dm_photo_v2 from public,anon,authenticated,service_role;

create function public.bowen_dm_photo_v2_cleanup()
returns integer language plpgsql security definer set search_path='' as $$
declare n integer;
begin
 with due as (
  select attachment from bowen_private.dm_photo_v2 where expires_at<=clock_timestamp()
   order by expires_at,attachment limit 128 for update skip locked
 )
 delete from bowen_private.dm_photo_v2 x using due where x.attachment=due.attachment;
 get diagnostics n=row_count;
 -- V1 maintains the shared daily quota rows that both versions use.
 return n;
end$$;
revoke all on function public.bowen_dm_photo_v2_cleanup() from public,anon,authenticated,service_role;
grant execute on function public.bowen_dm_photo_v2_cleanup() to service_role;

create function public.bowen_dm_photo_v2(p_actor uuid,op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare a uuid:=p_actor; b uuid; th uuid; mid uuid; t bowen_private.dm_threads;
 m bowen_private.dm_messages; pic bowen_private.dm_photo_v2;
 jpg bytea; proof bytea; n bigint; used bigint; budget bigint; stamp timestamptz;
 local_day date:=(statement_timestamp() at time zone 'Asia/Shanghai')::date;
begin
 if not bowen_private.photo_verified(a) then return jsonb_build_object('status','login'); end if;
 if op is null or op not in ('capabilities','send','get') or jsonb_typeof(p) is distinct from 'object'
 then return jsonb_build_object('status','invalid'); end if;
 if op='capabilities' then return jsonb_build_object('status','ok','enabled',
  exists(select 1 from bowen_private.dm_photo_v2_config c where c.singleton and c.enabled)); end if;
 perform 1 from bowen_private.dm_photo_v2_config c where c.singleton and c.enabled for share;
 if not found then return jsonb_build_object('status','disabled'); end if;
 begin
  th=(p->>'thread')::uuid;
  mid=(p->>'attachment')::uuid;
 exception when invalid_text_representation then return jsonb_build_object('status','invalid'); end;
 if th is null or mid is null then return jsonb_build_object('status','invalid'); end if;
 select * into t from bowen_private.dm_threads q where q.id=th and a in (q.first_user,q.second_user);
 if not found then return jsonb_build_object('status','missing'); end if;
 -- Serialize with existing text, block and relay actions.
 if op='send' then perform pg_advisory_xact_lock(hashtextextended(a::text,4072)); end if;
 perform pg_advisory_xact_lock(hashtextextended(t.first_user::text||t.second_user::text,4071));
 select * into t from bowen_private.dm_threads q where q.id=th and a in (q.first_user,q.second_user) for update;
 if not found then return jsonb_build_object('status','missing'); end if;
 b=case when a=t.first_user then t.second_user else t.first_user end;
 if not bowen_private.photo_thread_allowed(t,a,b) then return jsonb_build_object('status','denied'); end if;
 if op='get' then
  select * into pic from bowen_private.dm_photo_v2 x where x.attachment=mid and x.thread_id=th
   and (x.sender_id,x.recipient_id) in ((a,b),(b,a)) and x.expires_at>clock_timestamp();
  if not found then return jsonb_build_object('status','missing'); end if;
  budget=octet_length(pic.jpg);
  insert into bowen_private.chat_photo_relay_daily(day) values(local_day) on conflict(day) do nothing;
  update bowen_private.chat_photo_relay_daily d set downloaded=d.downloaded+budget
   where d.day=local_day and d.downloaded+budget<=33554432;
  if not found then return jsonb_build_object('status','capacity'); end if;
  if pic.expires_at<=clock_timestamp() then
   update bowen_private.chat_photo_relay_daily d set downloaded=d.downloaded-budget where d.day=local_day;
   return jsonb_build_object('status','missing');
  end if;
  return jsonb_build_object('status','ok','attachment',mid,'thread',th,'expires_at',pic.expires_at,
   'data',bowen_private.photo_b64(pic.jpg));
 end if;

 jpg=bowen_private.photo_unb64(p->>'data',1048576);
 proof=bowen_private.photo_unb64(p->>'input_hash',32);
 if coalesce(octet_length(jpg),0)<64 or octet_length(proof) is distinct from 32 or encode(substr(jpg,1,3),'hex')<>'ffd8ff'
  or encode(substr(jpg,octet_length(jpg)-1,2),'hex')<>'ffd9' then return jsonb_build_object('status','invalid'); end if;
 select * into m from bowen_private.dm_messages where id=mid;
 if found then
  if m.thread_id<>th or m.sender_id<>a or m.body<>'[照片]' then return jsonb_build_object('status','conflict'); end if;
  select * into pic from bowen_private.dm_photo_v2 where attachment=mid;
  if not found then
   -- Do not treat an old v1 ciphertext as a v2 send receipt.
   if exists(select 1 from bowen_private.chat_photo_relay where attachment=mid and expires_at>clock_timestamp())
    then return jsonb_build_object('status','conflict'); end if;
   return jsonb_build_object('status','ok','attachment',mid,'relay_status','already_anchored');
  end if;
  if pic.input_hash<>proof then return jsonb_build_object('status','conflict'); end if;
  if pic.expires_at<=clock_timestamp() then return jsonb_build_object('status','ok','attachment',mid,'relay_status','already_anchored'); end if;
  return jsonb_build_object('status','ok','attachment',mid,'relay_status','stored','expires_at',pic.expires_at);
 end if;

 -- Reuse V1 lock and transport quotas. Limit V2 to a smaller share of private storage,
 -- so an older V1 writer (unchanged) cannot increase the combined absolute limit too far.
 perform pg_advisory_xact_lock(hashtextextended('bowen-chat-photo-v1',4103));
 perform public.bowen_chat_photo_relay_cleanup(128);
 perform public.bowen_dm_photo_v2_cleanup();
 budget=octet_length(jpg);
 select sum(c),sum(s) into n,used from (
  select count(*) c,coalesce(sum(octet_length(ciphertext)),0) s from bowen_private.chat_photo_relay
  union all select count(*) c,coalesce(sum(octet_length(q.jpg)),0) s from bowen_private.dm_photo_v2 q
 ) q;
 if n>=128 or used+budget>16777216 then return jsonb_build_object('status','capacity'); end if;
 select count(*),coalesce(sum(octet_length(q.jpg)),0) into n,used from bowen_private.dm_photo_v2 q;
 if n>=48 or used+budget>6291456 then return jsonb_build_object('status','capacity'); end if;
 select sum(c),sum(s) into n,used from (
  select count(*) c,coalesce(sum(octet_length(ciphertext)),0) s from bowen_private.chat_photo_relay where sender_id=a
  union all select count(*) c,coalesce(sum(octet_length(q.jpg)),0) s from bowen_private.dm_photo_v2 q where q.sender_id=a
 ) q;
 if n>=8 or used+budget>3145728 then return jsonb_build_object('status','capacity'); end if;
 select sum(c),sum(s) into n,used from (
  select count(*) c,coalesce(sum(octet_length(ciphertext)),0) s from bowen_private.chat_photo_relay where recipient_id=b
  union all select count(*) c,coalesce(sum(octet_length(q.jpg)),0) s from bowen_private.dm_photo_v2 q where q.recipient_id=b
 ) q;
 if n>=8 or used+budget>3145728 then return jsonb_build_object('status','capacity'); end if;
 if (select count(*) from bowen_private.dm_messages q where q.sender_id=a and q.body='[照片]' and q.created_at>clock_timestamp()-interval '24 hours')>=12
  then return jsonb_build_object('status','limited'); end if;
 insert into bowen_private.chat_photo_relay_daily(day) values(local_day) on conflict(day) do nothing;
 update bowen_private.chat_photo_relay_daily d set uploaded=d.uploaded+budget
  where d.day=local_day and d.uploaded+budget<=33554432;
 if not found then return jsonb_build_object('status','capacity'); end if;
 -- Match the current text-message limits and update under the same sender/thread locks.
 -- The gateway authenticated a and only service_role can invoke this function.
 stamp=clock_timestamp();
 if (select count(*) from bowen_private.dm_messages d where d.sender_id=a and d.created_at>stamp-interval '10 seconds')>=5
  or (select count(*) from bowen_private.dm_messages d where d.sender_id=a and d.created_at>stamp-interval '1 day')>=150 then
  update bowen_private.chat_photo_relay_daily d set uploaded=d.uploaded-budget where d.day=local_day;
  return jsonb_build_object('status','limited');
 end if;
 insert into bowen_private.dm_messages(id,thread_id,sender_id,body,created_at)
  values(mid,th,a,'[照片]',stamp) on conflict do nothing;
 if not found then
  update bowen_private.chat_photo_relay_daily d set uploaded=d.uploaded-budget where d.day=local_day;
  return jsonb_build_object('status','conflict');
 end if;
 update bowen_private.dm_threads set updated_at=stamp where id=th;
 insert into bowen_private.dm_photo_v2(attachment,thread_id,sender_id,recipient_id,jpg,input_hash,created_at,expires_at)
  values(mid,th,a,b,jpg,proof,stamp,stamp+interval '24 hours');
 return jsonb_build_object('status','ok','attachment',mid,'relay_status','stored','expires_at',stamp+interval '24 hours');
end$$;
revoke all on function public.bowen_dm_photo_v2(uuid,text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_dm_photo_v2(uuid,text,jsonb) to service_role;
commit;
