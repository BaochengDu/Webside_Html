-- This creates a disabled private relay. The DM anchor holds only [照片].
-- Requires existing DM, profile-network, chat-retention and application notices.
begin;
create table bowen_private.chat_photo_relay_config(
 singleton boolean primary key default true check(singleton),
 enabled boolean not null default false
);
insert into bowen_private.chat_photo_relay_config default values;
create table bowen_private.chat_photo_device_keys(
 owner_id uuid primary key references public.profiles(id) on delete cascade,
 key_id uuid not null,
 spki bytea not null check(octet_length(spki)=91),
 changed_at timestamptz not null default clock_timestamp()
);
create table bowen_private.chat_photo_relay_daily(
 day date primary key,
 uploaded bigint not null default 0 check(uploaded between 0 and 33554432),
 downloaded bigint not null default 0 check(downloaded between 0 and 33554432)
);
create table bowen_private.chat_photo_relay(
 attachment uuid primary key references bowen_private.dm_messages(id) on delete cascade,
 thread_id uuid not null references bowen_private.dm_threads(id) on delete cascade,
 sender_id uuid not null references public.profiles(id) on delete cascade,
 recipient_id uuid not null references public.profiles(id) on delete cascade,
 recipient_key_id uuid not null,
 ephemeral_spki bytea not null check(octet_length(ephemeral_spki)=91),
 iv bytea not null check(octet_length(iv)=12),
 ciphertext bytea not null check(octet_length(ciphertext) between 48 and 1048576),
 ack_sha256 bytea not null check(octet_length(ack_sha256)=32),
 reads smallint not null default 0 check(reads between 0 and 6),
 created_at timestamptz not null default clock_timestamp(),
 expires_at timestamptz not null,
 check(sender_id<>recipient_id),
 check(expires_at>created_at and expires_at<=created_at+interval '24 hours')
);
create index chat_photo_relay_exp on bowen_private.chat_photo_relay(expires_at,attachment);
create index chat_photo_relay_received on bowen_private.chat_photo_relay(recipient_id,thread_id,recipient_key_id,expires_at);
alter table bowen_private.chat_photo_relay_config enable row level security;
alter table bowen_private.chat_photo_device_keys enable row level security;
alter table bowen_private.chat_photo_relay enable row level security;
alter table bowen_private.chat_photo_relay_daily enable row level security;
revoke all on bowen_private.chat_photo_relay_config,bowen_private.chat_photo_device_keys,bowen_private.chat_photo_relay,bowen_private.chat_photo_relay_daily
 from public,anon,authenticated,service_role;

create function bowen_private.photo_b64(value bytea) returns text language sql immutable set search_path='' as $$
 select rtrim(translate(replace(encode(value,'base64'),chr(10),''),'+/','-_'),'=')
$$;
create function bowen_private.photo_unb64(value text, cap int) returns bytea language plpgsql immutable set search_path='' as $$
declare raw bytea;
begin
 if value is null or length(value)>(cap*4+2)/3 or value!~'^[A-Za-z0-9_-]+$' or length(value)%4=1 then return null; end if;
 raw=decode(translate(value,'-_','+/')||repeat('=',(4-length(value)%4)%4),'base64');
 if octet_length(raw)>cap or bowen_private.photo_b64(raw)<>value then return null; end if;
 return raw;
exception when invalid_parameter_value or data_exception then return null;
end$$;
create function bowen_private.photo_p256(value bytea) returns boolean language sql immutable set search_path='' as $$
 select coalesce(octet_length(value)=91 and encode(substr(value,1,27),'hex')='3059301306072a8648ce3d020106082a8648ce3d03010703420004',false)
$$;
create function bowen_private.photo_verified(who uuid) returns boolean language sql stable set search_path='' as $$
 select exists(select 1 from public.profiles p join auth.users u on u.id=p.id
  where p.id=who and p.username is not null and u.email_confirmed_at is not null)
$$;
create function bowen_private.photo_thread_allowed(t bowen_private.dm_threads, a uuid,b uuid) returns boolean language sql stable set search_path='' as $$
 select coalesce((a,b) in ((t.first_user,t.second_user),(t.second_user,t.first_user))
  and bowen_private.photo_verified(b)
  and ((t.status='accepted' and not t.friend_only) or bowen_private.is_mutual_follow(a,b))
  and not exists(select 1 from bowen_private.dm_blocks where (blocker,blocked) in ((a,b),(b,a))),false)
$$;
revoke all on function bowen_private.photo_b64(bytea),bowen_private.photo_unb64(text,int),bowen_private.photo_p256(bytea),
 bowen_private.photo_verified(uuid),bowen_private.photo_thread_allowed(bowen_private.dm_threads,uuid,uuid)
 from public,anon,authenticated,service_role;

create function public.bowen_chat_photo_relay_cleanup(p_limit integer default 128)
returns integer language plpgsql security definer set search_path='' as $$
declare n integer;
begin
 with due as (
  select x.attachment from bowen_private.chat_photo_relay x where x.expires_at<=clock_timestamp()
   order by x.expires_at,x.attachment limit least(greatest(coalesce(p_limit,128),1),256)
   for update skip locked
 )
 delete from bowen_private.chat_photo_relay x using due where x.attachment=due.attachment;
 get diagnostics n=row_count;
 delete from bowen_private.chat_photo_relay_daily d where d.day<(statement_timestamp() at time zone 'Asia/Shanghai')::date-7;
 return n;
end$$;
revoke all on function public.bowen_chat_photo_relay_cleanup(integer) from public,anon,authenticated,service_role;
grant execute on function public.bowen_chat_photo_relay_cleanup(integer) to service_role;

create function public.bowen_chat_photo_relay(op text,p jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare a uuid:=auth.uid(); b uuid; thread uuid; mid uuid; kid uuid;
 t bowen_private.dm_threads; k bowen_private.chat_photo_device_keys;
 old bowen_private.dm_messages; x bowen_private.chat_photo_relay;
 spki bytea; iv bytea; sealed bytea; proof bytea;
 reply jsonb; items jsonb; n bigint; bytes bigint; stamp timestamptz; local_day date:=(statement_timestamp() at time zone 'Asia/Shanghai')::date;
begin
 if not bowen_private.photo_verified(a) then return jsonb_build_object('status','login'); end if;
 if op is null or op not in ('capabilities','key_register','key_lookup','send','list','get','ack') or jsonb_typeof(p)<>'object'
 then return jsonb_build_object('status','invalid'); end if;
 if op='capabilities' then
  return jsonb_build_object('status','ok','version',1,'enabled',
   exists(select 1 from bowen_private.chat_photo_relay_config c where c.singleton and c.enabled),
   'owner_id',a,'active_key_id',(select dk.key_id from bowen_private.chat_photo_device_keys dk where dk.owner_id=a));
 end if;
 -- Hold a shared switch lock through each operation; operator disable wins against queued uploads.
 perform 1 from bowen_private.chat_photo_relay_config c where c.singleton and c.enabled for share;
 if not found then return jsonb_build_object('status','disabled'); end if;
 begin
  thread=(p->>'thread')::uuid;
  mid=(p->>'attachment')::uuid;
  kid=(case when op='send' then p->>'recipient_key_id' else p->>'key_id' end)::uuid;
 exception when invalid_text_representation then return jsonb_build_object('status','invalid'); end;
 if op='key_register' then
  if p ? 'owner_id' and (p->>'owner_id') is distinct from a::text then return jsonb_build_object('status','denied'); end if;
  if kid is null then return jsonb_build_object('status','invalid'); end if;
  spki=bowen_private.photo_unb64(p->>'spki',91);
  if not bowen_private.photo_p256(spki) then return jsonb_build_object('status','invalid'); end if;
  perform pg_advisory_xact_lock(hashtextextended(a::text,4104));
  select * into k from bowen_private.chat_photo_device_keys where owner_id=a for update;
  if found and k.key_id=kid then
   if k.spki<>spki then return jsonb_build_object('status','conflict'); end if;
   return jsonb_build_object('status','ok','key_id',kid,'owner_id',a);
  end if;
  if found and k.changed_at>clock_timestamp()-interval '10 seconds' then return jsonb_build_object('status','limited'); end if;
  insert into bowen_private.chat_photo_device_keys(owner_id,key_id,spki) values(a,kid,spki)
   on conflict(owner_id) do update set key_id=excluded.key_id,spki=excluded.spki,changed_at=clock_timestamp();
  return jsonb_build_object('status','ok','key_id',kid,'owner_id',a);
 end if;
 if thread is null or (op in ('send','get','ack') and mid is null) or (op<>'key_lookup' and kid is null) then
  return jsonb_build_object('status','invalid');
 end if;
 select * into t from bowen_private.dm_threads q where q.id=thread and a in (q.first_user,q.second_user);
 if not found then return jsonb_build_object('status','missing'); end if;
 if op='send' then perform pg_advisory_xact_lock(hashtextextended(a::text,4072)); end if;
 if op in ('send','get','ack') then
  perform pg_advisory_xact_lock(hashtextextended(t.first_user::text||t.second_user::text,4071));
  select * into t from bowen_private.dm_threads q where q.id=thread and a in (q.first_user,q.second_user);
  if not found then return jsonb_build_object('status','missing'); end if;
 end if;
 b=case when a=t.first_user then t.second_user else t.first_user end;
 if not bowen_private.photo_thread_allowed(t,a,b) then return jsonb_build_object('status','denied'); end if;
 if op='key_lookup' then
  select * into k from bowen_private.chat_photo_device_keys where owner_id=b;
  if not found then return jsonb_build_object('status','key_missing'); end if;
  return jsonb_build_object('status','ok','sender_id',a,'recipient_id',b,'recipient_key_id',k.key_id,'recipient_spki',bowen_private.photo_b64(k.spki));
 end if;
 if op='list' then
  select coalesce(jsonb_agg(to_jsonb(q) order by q.expires_at,q.attachment),'[]') into items from (
   select m.attachment,m.expires_at from bowen_private.chat_photo_relay m
   where m.recipient_id=a and m.thread_id=thread and m.recipient_key_id=kid and m.expires_at>clock_timestamp()
   order by m.expires_at,m.attachment limit 8
  ) q;
  return jsonb_build_object('status','ok','items',items);
 end if;
 if op in ('get','ack') then
  select * into x from bowen_private.chat_photo_relay q where q.attachment=mid and
   q.recipient_id=a and q.sender_id=b and q.thread_id=thread and q.recipient_key_id=kid and q.expires_at>clock_timestamp();
  if not found then return jsonb_build_object('status','missing'); end if;
  if op='ack' then
   proof=bowen_private.photo_unb64(p->>'ack_token',32);
   if octet_length(proof) is distinct from 32 or sha256(proof) is distinct from x.ack_sha256
   then return jsonb_build_object('status','denied'); end if;
   delete from bowen_private.chat_photo_relay q where q.attachment=mid and q.recipient_id=a;
   return jsonb_build_object('status','ok','attachment',mid);
  end if;
  if x.reads>=6 then return jsonb_build_object('status','limited'); end if;
  bytes=octet_length(x.ciphertext);
  insert into bowen_private.chat_photo_relay_daily(day) values(local_day) on conflict(day) do nothing;
  update bowen_private.chat_photo_relay_daily d set downloaded=downloaded+bytes
   where d.day=local_day and d.downloaded+bytes<=33554432;
  if not found then return jsonb_build_object('status','capacity'); end if;
  update bowen_private.chat_photo_relay q set reads=reads+1 where q.attachment=mid and q.expires_at>clock_timestamp();
  if not found then
   update bowen_private.chat_photo_relay_daily d set downloaded=downloaded-bytes where d.day=local_day;
   return jsonb_build_object('status','missing');
  end if;
  return jsonb_build_object('status','ok','thread',thread,'attachment',mid,'sender_id',b,'recipient_id',a,
   'recipient_key_id',kid,'ephemeral_spki',bowen_private.photo_b64(x.ephemeral_spki),'iv',bowen_private.photo_b64(x.iv),
   'ciphertext',bowen_private.photo_b64(x.ciphertext),'expires_at',x.expires_at);
 end if;
 spki=bowen_private.photo_unb64(p->>'ephemeral_spki',91);
 iv=bowen_private.photo_unb64(p->>'iv',12);
 sealed=bowen_private.photo_unb64(p->>'ciphertext',1048576);
 proof=bowen_private.photo_unb64(p->>'ack_sha256',32);
 if not bowen_private.photo_p256(spki) or octet_length(iv) is distinct from 12
  or coalesce(octet_length(sealed),0)<48 or octet_length(proof) is distinct from 32
 then return jsonb_build_object('status','invalid'); end if;
 -- UUID is the durable idempotency key. Tombstone is just canonical "[照片]" text.
 select * into old from bowen_private.dm_messages m where m.id=mid;
 if found then
  if old.thread_id<>thread or old.sender_id<>a or old.body<>'[照片]' then return jsonb_build_object('status','conflict'); end if;
  select * into x from bowen_private.chat_photo_relay q where q.attachment=mid and q.expires_at>clock_timestamp();
  if not found then return jsonb_build_object('status','ok','attachment',mid,'relay_status','already_anchored'); end if;
  if (x.recipient_key_id,x.ephemeral_spki,x.iv,x.ciphertext,x.ack_sha256) is distinct from (kid,spki,iv,sealed,proof)
   then return jsonb_build_object('status','conflict'); end if;
  return jsonb_build_object('status','ok','attachment',mid,'relay_status','queued','expires_at',x.expires_at);
 end if;
 -- Serialize caps across all writers, while maintaining the DM lock order.
 perform pg_advisory_xact_lock(hashtextextended('bowen-chat-photo-v1',4103));
 select * into k from bowen_private.chat_photo_device_keys where owner_id=b and key_id=kid for share;
 if not found then return jsonb_build_object('status','key_changed'); end if;
 perform public.bowen_chat_photo_relay_cleanup(128);
 select count(*),coalesce(sum(octet_length(q.ciphertext)),0) into n,bytes from bowen_private.chat_photo_relay q;
 if n>=128 or bytes+octet_length(sealed)>16777216 then return jsonb_build_object('status','capacity'); end if;
 select count(*),coalesce(sum(octet_length(q.ciphertext)),0) into n,bytes from bowen_private.chat_photo_relay q where q.sender_id=a;
 if n>=8 or bytes+octet_length(sealed)>3145728 then return jsonb_build_object('status','capacity'); end if;
 select count(*),coalesce(sum(octet_length(q.ciphertext)),0) into n,bytes from bowen_private.chat_photo_relay q where q.recipient_id=b;
 if n>=8 or bytes+octet_length(sealed)>3145728 then return jsonb_build_object('status','capacity'); end if;
 if (select count(*) from bowen_private.dm_messages m where m.sender_id=a and m.body='[照片]' and m.created_at>clock_timestamp()-interval '24 hours')>=12
 then return jsonb_build_object('status','limited'); end if;
 bytes=octet_length(sealed);
 insert into bowen_private.chat_photo_relay_daily(day) values(local_day) on conflict(day) do nothing;
 update bowen_private.chat_photo_relay_daily d set uploaded=uploaded+bytes
  where d.day=local_day and d.uploaded+bytes<=33554432;
 if not found then return jsonb_build_object('status','capacity'); end if;
 reply=public.bowen_direct_message_op('send',jsonb_build_object('id',thread,'message',mid,'body','[照片]'));
 if reply->>'status' is distinct from 'ok' then
  update bowen_private.chat_photo_relay_daily d set uploaded=uploaded-bytes where d.day=local_day;
  return reply;
 end if;
 stamp=clock_timestamp();
 insert into bowen_private.chat_photo_relay(attachment,thread_id,sender_id,recipient_id,recipient_key_id,ephemeral_spki,iv,ciphertext,ack_sha256,created_at,expires_at)
 values(mid,thread,a,b,kid,spki,iv,sealed,proof,stamp,stamp+interval '24 hours');
 return jsonb_build_object('status','ok','attachment',mid,'relay_status','queued','expires_at',stamp+interval '24 hours');
end$$;
revoke all on function public.bowen_chat_photo_relay(text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_chat_photo_relay(text,jsonb) to authenticated;
commit;
