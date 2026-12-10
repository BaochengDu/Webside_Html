begin;
create table bowen_private.dm_threads (
 id uuid primary key default gen_random_uuid(),
 first_user uuid not null references public.profiles(id) on delete cascade,
 second_user uuid not null references public.profiles(id) on delete cascade,
 requester uuid not null,
 status text not null default 'pending' check (status in ('pending','accepted','declined')),
 request_read boolean not null default false,
 updated_at timestamptz not null default clock_timestamp(),
 first_read_seq bigint not null default 0,
 second_read_seq bigint not null default 0,
 unique (first_user,second_user),
 check (first_user<second_user and requester in (first_user,second_user))
);
create index dm_threads_first on bowen_private.dm_threads(first_user,updated_at desc,id desc);
create index dm_threads_second on bowen_private.dm_threads(second_user,updated_at desc,id desc);
create table bowen_private.dm_messages (
 id uuid primary key,
 seq bigint generated always as identity unique,
 thread_id uuid not null references bowen_private.dm_threads(id) on delete cascade,
 sender_id uuid not null,
 body text not null check(char_length(btrim(body)) between 1 and 1000),
 created_at timestamptz not null default clock_timestamp()
);
create index dm_messages_page on bowen_private.dm_messages(thread_id,created_at desc,id desc);
create index dm_messages_unread on bowen_private.dm_messages(thread_id,seq);
create table bowen_private.dm_blocks (
 blocker uuid not null references public.profiles(id) on delete cascade,
 blocked uuid not null references public.profiles(id) on delete cascade,
 primary key(blocker,blocked),
 check(blocker<>blocked)
);
-- A single daily request counter for each sender; rejected, unknown or blocked
-- handles consume the same budget. No recipient or text is recorded here.
create table bowen_private.dm_request_limits (
 sender_id uuid primary key references public.profiles(id) on delete cascade,
 day date not null,
 attempts integer not null check(attempts between 1 and 5)
);
create index dm_messages_burst on bowen_private.dm_messages(sender_id,created_at desc);
alter table bowen_private.dm_threads enable row level security;
alter table bowen_private.dm_messages enable row level security;
alter table bowen_private.dm_blocks enable row level security;
alter table bowen_private.dm_request_limits enable row level security;
revoke all on bowen_private.dm_threads,bowen_private.dm_messages,bowen_private.dm_blocks,bowen_private.dm_request_limits
 from public,anon,authenticated,service_role;

create or replace function bowen_private.dm_thread_view(t bowen_private.dm_threads, actor uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'id',t.id,'username',p.username,'nickname',p.nickname,'status',t.status,
  'direction',case when t.requester=actor then 'outgoing' else 'incoming' end,
  'updated_at',t.updated_at,
  'blocked_by_me',exists(select 1 from bowen_private.dm_blocks b where b.blocker=actor and b.blocked=p.id),
  'can_send',t.status='accepted' and not exists(select 1 from bowen_private.dm_blocks b where
     (b.blocker,b.blocked) in ((actor,p.id),(p.id,actor))),
  'unread', (case when t.status='pending' and t.requester<>actor and not t.request_read then 1 else 0 end)
    +(select count(*) from bowen_private.dm_messages m where m.thread_id=t.id and m.sender_id<>actor
     and m.seq>case when actor=t.first_user then t.first_read_seq else t.second_read_seq end)
 )
 from public.profiles p where p.id=case when actor=t.first_user then t.second_user when actor=t.second_user then t.first_user end
$$;
revoke all on function bowen_private.dm_thread_view(bowen_private.dm_threads,uuid) from public,anon,authenticated,service_role;

create or replace function public.bowen_direct_message_op(op text, p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); peer uuid; low_uid uuid; high_uid uuid; rid uuid; mid uuid;
 t bowen_private.dm_threads; previous bowen_private.dm_messages; msg text; direction_handle text;
 cursor_time timestamptz; cursor_id uuid; messages jsonb; result_count int; unread bigint;
 stamp timestamptz; target_seq bigint; is_blocked boolean;
begin
 if actor is null or not exists(select 1 from auth.users u join public.profiles a on a.id=u.id
  where u.id=actor and u.email_confirmed_at is not null and a.username is not null)
 then return jsonb_build_object('status','login'); end if;

 if op in ('summary','list','thread') then
  cursor_time=(p->>'before')::timestamptz;cursor_id=(p->>'prior')::uuid;
  if (cursor_time is null)<>(cursor_id is null) then return jsonb_build_object('status','invalid'); end if;
  if op in ('summary','list') then
   select coalesce(sum((case when x.status='pending' and x.requester<>actor and not x.request_read then 1 else 0 end)
    +(select count(*) from bowen_private.dm_messages m where m.thread_id=x.id and m.sender_id<>actor
      and m.seq>case when actor=x.first_user then x.first_read_seq else x.second_read_seq end)),0)::bigint into unread
    from bowen_private.dm_threads x where actor in (x.first_user,x.second_user);
   if op='summary' then return jsonb_build_object('status','ok','unread',unread); end if;
   select coalesce(jsonb_agg(q.payload order by q.updated_at desc,q.id desc),'[]'::jsonb),count(*) into messages,result_count
   from (select x.id,x.updated_at,bowen_private.dm_thread_view(x,actor) payload
    from bowen_private.dm_threads x where actor in (x.first_user,x.second_user)
    and (cursor_time is null or (x.updated_at,x.id)<(cursor_time,cursor_id))
    order by x.updated_at desc,x.id desc limit 21) q;
   return jsonb_build_object('status','ok','unread',unread,'items',messages-20,'has_more',result_count>20);
  end if;
  rid=(p->>'id')::uuid;
  select x.* into t from bowen_private.dm_threads x where x.id=rid and actor in (x.first_user,x.second_user);
  if not found then return jsonb_build_object('status','missing'); end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',q.id,'body',q.body,'mine',q.sender_id=actor,'created_at',q.created_at)
   order by q.created_at desc,q.id desc),'[]'::jsonb),count(*) into messages,result_count
   from (select m.id,m.body,m.sender_id,m.created_at from bowen_private.dm_messages m where m.thread_id=t.id
    and (cursor_time is null or (m.created_at,m.id)<(cursor_time,cursor_id))
    order by m.created_at desc,m.id desc limit 31) q;
  return jsonb_build_object('status','ok','thread',bowen_private.dm_thread_view(t,actor),'messages',messages-30,'has_more',result_count>30);
 end if;

 if op='request' then
  stamp=clock_timestamp();
  direction_handle=lower(regexp_replace(btrim(coalesce(p->>'handle','')),'^@',''));
  if direction_handle !~ '^[a-z0-9_]{3,32}$' then return jsonb_build_object('status','invalid'); end if;
  insert into bowen_private.dm_request_limits as l(sender_id,day,attempts)
    values(actor,(stamp at time zone 'Asia/Shanghai')::date,1)
   on conflict(sender_id) do update set day=excluded.day,attempts=case when l.day<>excluded.day then 1 else l.attempts+1 end
   where l.day<>excluded.day or l.attempts<5;
  if not found then return jsonb_build_object('status','limited'); end if;
  select a.id into peer from public.profiles a join auth.users u on u.id=a.id
   where a.username=direction_handle and a.id<>actor and u.email_confirmed_at is not null;
  if peer is null then return jsonb_build_object('status','denied'); end if;
  low_uid=least(actor,peer); high_uid=greatest(actor,peer);
  perform pg_advisory_xact_lock(hashtextextended(low_uid::text||high_uid::text,4071));
  if exists(select 1 from bowen_private.dm_blocks b where (b.blocker,b.blocked) in ((actor,peer),(peer,actor)))
   then return jsonb_build_object('status','denied'); end if;
  select x.* into t from bowen_private.dm_threads x where (x.first_user,x.second_user)=(low_uid,high_uid) for update;
  if not found then
   insert into bowen_private.dm_threads (first_user,second_user,requester) values(low_uid,high_uid,actor) returning id into rid;
   return jsonb_build_object('status','ok','id',rid);
  end if;
  if t.status='declined' then
   if t.requester=actor then return jsonb_build_object('status','denied'); end if;
   update bowen_private.dm_threads x set requester=actor,status='pending',request_read=false,updated_at=clock_timestamp() where x.id=t.id;
  end if;
  return jsonb_build_object('status','ok','id',t.id);
 end if;

 if op not in ('accept','decline','read','block','unblock','send') then return jsonb_build_object('status','invalid'); end if;
 rid=(p->>'id')::uuid;
 select x.* into t from bowen_private.dm_threads x where x.id=rid and actor in (x.first_user,x.second_user);
 if not found then return jsonb_build_object('status','missing'); end if;
 if op='send' then perform pg_advisory_xact_lock(hashtextextended(actor::text,4072)); end if;
 perform pg_advisory_xact_lock(hashtextextended(t.first_user::text||t.second_user::text,4071));
 select x.* into t from bowen_private.dm_threads x where x.id=rid and actor in (x.first_user,x.second_user) for update;
 if not found then return jsonb_build_object('status','missing'); end if;
 peer=case when actor=t.first_user then t.second_user else t.first_user end;
 is_blocked=exists(select 1 from bowen_private.dm_blocks b where (b.blocker,b.blocked) in ((actor,peer),(peer,actor)));
 if op='block' then
  insert into bowen_private.dm_blocks values(actor,peer) on conflict do nothing;
  update bowen_private.dm_threads x set status='declined',request_read=true,updated_at=clock_timestamp()
   where x.id=rid and x.status='pending';
  return jsonb_build_object('status','ok','id',rid);
 end if;
 if op='unblock' then
  delete from bowen_private.dm_blocks where blocker=actor and blocked=peer;
  return jsonb_build_object('status','ok','id',rid);
 end if;
 if op='read' then
  mid=(p->>'message')::uuid;
  if mid is not null then
   select m.seq into target_seq from bowen_private.dm_messages m where m.id=mid and m.thread_id=rid;
   if not found then return jsonb_build_object('status','missing'); end if;
  end if;
  update bowen_private.dm_threads x set
   first_read_seq=case when actor=x.first_user and target_seq is not null then greatest(x.first_read_seq,target_seq) else x.first_read_seq end,
   second_read_seq=case when actor=x.second_user and target_seq is not null then greatest(x.second_read_seq,target_seq) else x.second_read_seq end,
   request_read=case when x.requester<>actor then true else x.request_read end where x.id=rid;
  return jsonb_build_object('status','ok','id',rid);
 end if;
 if is_blocked then return jsonb_build_object('status','denied'); end if;
 if op in ('accept','decline') then
  if t.status<>'pending' or actor=t.requester then return jsonb_build_object('status','denied'); end if;
  update bowen_private.dm_threads x set status=case when op='accept' then 'accepted' else 'declined' end,
   request_read=true,updated_at=clock_timestamp() where x.id=rid;
  return jsonb_build_object('status','ok','id',rid);
 end if;
 if t.status<>'accepted' then return jsonb_build_object('status','denied'); end if;
 mid=(p->>'message')::uuid; msg=btrim(coalesce(p->>'body',''));
 if mid is null or char_length(msg) not between 1 and 1000 then return jsonb_build_object('status','invalid'); end if;
 select m.* into previous from bowen_private.dm_messages m where m.id=mid;
 if found then
  if previous.thread_id=rid and previous.sender_id=actor and previous.body=msg then
   return jsonb_build_object('status','ok','id',mid);
  end if;
  return jsonb_build_object('status','invalid');
 end if;
 stamp=clock_timestamp();
 if (select count(*) from bowen_private.dm_messages m where m.sender_id=actor and m.created_at>stamp-interval '10 seconds')>=5
  or (select count(*) from bowen_private.dm_messages m where m.sender_id=actor and m.created_at>stamp-interval '1 day')>=150
  then return jsonb_build_object('status','limited'); end if;
 insert into bowen_private.dm_messages(id,thread_id,sender_id,body,created_at) values(mid,rid,actor,msg,stamp) on conflict do nothing;
 if not found then return jsonb_build_object('status','invalid'); end if;
 update bowen_private.dm_threads set updated_at=stamp where id=rid;
 return jsonb_build_object('status','ok','id',mid);
end$$;
revoke all on function public.bowen_direct_message_op(text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_direct_message_op(text,jsonb) to authenticated;
commit;
