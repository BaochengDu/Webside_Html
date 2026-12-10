begin;
-- 30 rolling 24-hour days. Shared by reads, unread totals, and physical cleanup.
create function bowen_private.chat_history_cutoff()
returns timestamptz language sql stable set search_path='' as $$
 select statement_timestamp() - interval '720 hours'
$$;
revoke all on function bowen_private.chat_history_cutoff() from public,anon,authenticated,service_role;

create index dm_messages_retention on bowen_private.dm_messages(created_at,id);
create table bowen_private.ai_chat_history(
 owner_id uuid not null references public.profiles(id) on delete cascade,
 peer text not null check(peer in ('help','avatar')),
 id uuid not null,
 body text not null check(char_length(btrim(body)) between 1 and 12000),
 mine boolean not null,
 created_at timestamptz not null default clock_timestamp(),
 primary key(owner_id,peer,id)
);
create index ai_chat_history_page on bowen_private.ai_chat_history(owner_id,peer,created_at desc,id desc);
create index ai_chat_history_retention on bowen_private.ai_chat_history(created_at);
alter table bowen_private.ai_chat_history enable row level security;
revoke all on bowen_private.ai_chat_history from public,anon,authenticated,service_role;

create function public.bowen_ai_history_op(op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); ai text:=p->>'peer'; mark text:=p->>'id'; stamp timestamptz;
 cursor_time timestamptz; cursor_id uuid; payload jsonb; n int;
 saved bowen_private.ai_chat_history; message text;
begin
 if actor is null or not exists(select 1 from auth.users u join public.profiles a on a.id=u.id
  where u.id=actor and u.email_confirmed_at is not null and a.username is not null)
 then return jsonb_build_object('status','login'); end if;
 if ai is null or ai not in ('help','avatar') then return jsonb_build_object('status','invalid'); end if;
 if op='list' then
  begin
   cursor_time=(p->>'before')::timestamptz;
   cursor_id=(p->>'prior')::uuid;
  exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
   return jsonb_build_object('status','invalid');
  end;
  if (cursor_time is null)<>(cursor_id is null) then return jsonb_build_object('status','invalid'); end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',q.id,'body',q.body,'mine',q.mine,'created_at',q.created_at)
    order by q.created_at desc,q.id desc),'[]'::jsonb),count(*) into payload,n
   from (select h.id,h.body,h.mine,h.created_at from bowen_private.ai_chat_history h
    where h.owner_id=actor and h.peer=ai and h.created_at>=bowen_private.chat_history_cutoff()
     and (cursor_time is null or (h.created_at,h.id)<(cursor_time,cursor_id))
    order by h.created_at desc,h.id desc limit 31) q;
  return jsonb_build_object('status','ok','messages',payload-30,'has_more',n>30);
 end if;
 if op is distinct from 'append' or mark is null or
   mark !~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' or p ? 'created_at' or
   coalesce(jsonb_typeof(p->'mine'),'')<>'boolean' or coalesce(jsonb_typeof(p->'body'),'')<>'string'
 then return jsonb_build_object('status','invalid'); end if;
 message=btrim(p->>'body');
 if char_length(message) not between 1 and 12000 then return jsonb_build_object('status','invalid'); end if;
 insert into bowen_private.ai_chat_history(owner_id,peer,id,body,mine)
  values(actor,ai,mark::uuid,message,(p->>'mine')::boolean) on conflict do nothing returning created_at into stamp;
 if stamp is null then
  select h.* into saved from bowen_private.ai_chat_history h where h.owner_id=actor and h.peer=ai and h.id=mark::uuid;
  if saved.id is null or saved.created_at<bowen_private.chat_history_cutoff() or
   saved.body<>message or saved.mine<>(p->>'mine')::boolean
  then return jsonb_build_object('status','invalid'); end if;
  stamp=saved.created_at;
 end if;
 return jsonb_build_object('status','ok','id',mark::uuid,'created_at',stamp);
end$$;
revoke all on function public.bowen_ai_history_op(text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_ai_history_op(text,jsonb) to authenticated;

-- No cleanup is run by this migration. An optional, separately activated
-- pg_cron job calls this as the migration owner (postgres on Supabase).
create function bowen_private.purge_chat_history()
returns jsonb language plpgsql set search_path='' as $$
declare cutoff timestamptz:=bowen_private.chat_history_cutoff(); human_count int; ai_count int;
begin
 with old as (
  select m.id from bowen_private.dm_messages m where m.created_at<cutoff
   order by m.created_at,m.id limit 10000 for update skip locked
 )
 delete from bowen_private.dm_messages m using old where m.id=old.id;
 get diagnostics human_count=row_count;
 with old as (
  select h.owner_id,h.peer,h.id from bowen_private.ai_chat_history h where h.created_at<cutoff
   order by h.created_at limit 10000 for update skip locked
 )
 delete from bowen_private.ai_chat_history h using old where (h.owner_id,h.peer,h.id)=(old.owner_id,old.peer,old.id);
 get diagnostics ai_count=row_count;
 return jsonb_build_object('dm_deleted',human_count,'ai_deleted',ai_count);
end$$;
revoke all on function bowen_private.purge_chat_history() from public,anon,authenticated,service_role;

create or replace function bowen_private.dm_thread_view(t bowen_private.dm_threads, actor uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'id',t.id,'username',p.username,'nickname',p.nickname,'status',case when v.mutual and not v.blocked then 'accepted' when t.friend_only then 'declined' else t.status end,
  'direction',case when t.requester=actor then 'outgoing' else 'incoming' end,
  'updated_at',t.updated_at,
  'blocked_by_me',exists(select 1 from bowen_private.dm_blocks b where b.blocker=actor and b.blocked=p.id),
  'can_send',(v.mutual or (t.status='accepted' and not t.friend_only)) and not v.blocked,
  'online',(v.mutual or (t.status='accepted' and not t.friend_only)) and not v.blocked and exists(select 1 from bowen_private.dm_presence r
     where r.user_id=p.id and r.seen_at>statement_timestamp()-interval '90 seconds'),
  'unread', (case when t.status='pending' and not (v.mutual and not v.blocked) and t.requester<>actor and not t.request_read then 1 else 0 end)
    +(select count(*) from bowen_private.dm_messages m where m.thread_id=t.id and m.sender_id<>actor
     and m.created_at>=bowen_private.chat_history_cutoff() and m.seq>case when actor=t.first_user then t.first_read_seq else t.second_read_seq end)
 )
 from public.profiles p
 cross join lateral (select exists(select 1 from bowen_private.dm_blocks b where
    (b.blocker,b.blocked) in ((actor,p.id),(p.id,actor))) as blocked, bowen_private.is_mutual_follow(actor,p.id) as mutual) v
 where p.id=case when actor=t.first_user then t.second_user when actor=t.second_user then t.first_user end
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
   select coalesce(sum((case when x.status='pending' and x.requester<>actor and not x.request_read and not bowen_private.is_mutual_follow(x.first_user,x.second_user) then 1 else 0 end)
    +(select count(*) from bowen_private.dm_messages m where m.thread_id=x.id and m.sender_id<>actor
      and m.created_at>=bowen_private.chat_history_cutoff() and m.seq>case when actor=x.first_user then x.first_read_seq else x.second_read_seq end)),0)::bigint into unread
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
    and m.created_at>=bowen_private.chat_history_cutoff() and (cursor_time is null or (m.created_at,m.id)<(cursor_time,cursor_id))
    order by m.created_at desc,m.id desc limit 31) q;
  return jsonb_build_object('status','ok','thread',bowen_private.dm_thread_view(t,actor),'messages',messages-30,'has_more',result_count>30);
 end if;

 if op='friend_open' then
  direction_handle=lower(regexp_replace(btrim(coalesce(p->>'handle','')),'^@',''));
  if direction_handle !~ '^[a-z0-9_]{3,32}$' then return jsonb_build_object('status','invalid'); end if;
  select a.id into peer from public.profiles a join auth.users u on u.id=a.id
    where a.username=direction_handle and a.id<>actor and u.email_confirmed_at is not null;
  if peer is null then return jsonb_build_object('status','denied'); end if;
  perform pg_advisory_xact_lock(hashtextextended(least(actor,peer)::text||greatest(actor,peer)::text,4071));
  if not bowen_private.is_mutual_follow(actor,peer)
    or exists(select 1 from bowen_private.dm_blocks b where (b.blocker,b.blocked) in ((actor,peer),(peer,actor)))
  then return jsonb_build_object('status','denied'); end if;
  rid=bowen_private.dm_ensure_friend_thread(actor,peer);
  return jsonb_build_object('status','ok','id',rid);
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
  if bowen_private.is_mutual_follow(actor,peer) then
   return jsonb_build_object('status','ok','id',t.id);
  end if;
  if t.friend_only then
   -- Lost friendship: create a fresh, independent request without deleting message history.
   update bowen_private.dm_threads x set requester=actor,status='pending',friend_only=false,
    request_read=false,updated_at=clock_timestamp() where x.id=t.id;
   return jsonb_build_object('status','ok','id',t.id);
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
  delete from bowen_private.profile_follows f where (f.follower,f.followed) in ((actor,peer),(peer,actor));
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
   select m.seq into target_seq from bowen_private.dm_messages m where m.id=mid and m.thread_id=rid and m.created_at>=bowen_private.chat_history_cutoff();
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
 if not (t.status='accepted' and not t.friend_only) and not bowen_private.is_mutual_follow(actor,peer)
 then return jsonb_build_object('status','denied'); end if;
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
