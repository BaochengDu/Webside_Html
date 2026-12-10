begin;

create table bowen_private.app_events (
 id uuid primary key default gen_random_uuid(),
 recipient uuid not null references public.profiles(id) on delete cascade,
 actor uuid not null references public.profiles(id) on delete cascade,
 kind text not null check (kind in ('dm','follow','moment_like','mention')),
 resource_id uuid not null,
 dedup_key text not null check(length(dedup_key)<=100),
 created_at timestamptz not null,
 read_at timestamptz,
 unique(recipient,kind,dedup_key),
 check (recipient<>actor)
);
create index app_events_recent on bowen_private.app_events(recipient,created_at desc,id desc);
create index app_events_unread on bowen_private.app_events(recipient,created_at desc,id desc) where read_at is null;
create index app_events_age on bowen_private.app_events(created_at);
create index profile_incoming_follows_page on bowen_private.profile_follows(followed,created_at desc,follower);
alter table bowen_private.app_events enable row level security;
revoke all on bowen_private.app_events from public,anon,authenticated,service_role;

create function bowen_private.app_event_cutoff()
returns timestamptz language sql stable set search_path='' as $$
 select statement_timestamp()-interval '720 hours'
$$;
create function bowen_private.app_event_pair_blocked(a uuid,b uuid)
returns boolean language sql stable set search_path='' as $$
 select exists(select 1 from bowen_private.dm_blocks where (blocker,blocked) in ((a,b),(b,a)))
$$;

create function bowen_private.record_app_event(receiver uuid,sender uuid,event_kind text,ref uuid,group_key text,stamp timestamptz)
returns void language plpgsql security definer set search_path='' as $$
begin
 if receiver is null or sender is null or receiver=sender
   or bowen_private.app_event_pair_blocked(receiver,sender) then return; end if;
 if event_kind='dm' then
  -- Keep one stable ID per conversation/bucket. Latest child stays accessible
  -- even when the first child in the bucket ages out.
  insert into bowen_private.app_events as e(recipient,actor,kind,resource_id,dedup_key,created_at)
   values(receiver,sender,event_kind,ref,group_key,stamp)
   on conflict(recipient,kind,dedup_key) do update set resource_id=excluded.resource_id;
 elsif event_kind in ('follow','moment_like') then
  -- Unfollow/refollow and unlike/re-like do not resend a notification within one day.
  insert into bowen_private.app_events as e(recipient,actor,kind,resource_id,dedup_key,created_at)
   values(receiver,sender,event_kind,ref,group_key,stamp)
   on conflict(recipient,kind,dedup_key) do update set
    id=gen_random_uuid(),created_at=excluded.created_at,read_at=null
    where e.created_at<=excluded.created_at-interval '24 hours';
 elsif event_kind='mention' then
  insert into bowen_private.app_events(recipient,actor,kind,resource_id,dedup_key,created_at)
   values(receiver,sender,event_kind,ref,group_key,stamp) on conflict do nothing;
 end if;
end$$;

create function bowen_private.capture_app_dm_event()
returns trigger language plpgsql security definer set search_path='' as $$
declare other uuid;
begin
 select case when new.sender_id=t.first_user then t.second_user else t.first_user end into other
  from bowen_private.dm_threads t where t.id=new.thread_id and new.sender_id in (t.first_user,t.second_user);
 perform bowen_private.record_app_event(other,new.sender_id,'dm',new.id,
   new.thread_id::text||':'||floor(extract(epoch from new.created_at)/30)::bigint::text,new.created_at);
 return new;
end$$;
create trigger bowen_app_dm_event after insert on bowen_private.dm_messages
for each row execute function bowen_private.capture_app_dm_event();

create function bowen_private.capture_app_follow_event()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform bowen_private.record_app_event(new.followed,new.follower,'follow',new.follower,new.follower::text,new.created_at);
 return new;
end$$;
create trigger bowen_app_follow_event after insert on bowen_private.profile_follows
for each row execute function bowen_private.capture_app_follow_event();

create function bowen_private.capture_app_like_event()
returns trigger language plpgsql security definer set search_path='' as $$
declare owner uuid;
begin
 -- Visible Moments posts and replies only; no self or blocked notices.
 select g.author_id into owner from public.guestbook_posts g
   where g.id=new.post_id and bowen_private.post_visible(g.id);
 perform bowen_private.record_app_event(owner,new.user_id,'moment_like',new.post_id,
    new.user_id::text||':'||new.post_id::text,new.created_at);
 return new;
end$$;
create trigger bowen_app_like_event after insert on public.guestbook_likes
for each row execute function bowen_private.capture_app_like_event();

create function bowen_private.capture_app_mention_event()
returns trigger language plpgsql security definer set search_path='' as $$
declare sender uuid;
begin
 select g.author_id into sender from public.guestbook_posts g
  where g.id=new.post_id and bowen_private.post_visible(g.id);
 perform bowen_private.record_app_event(new.recipient,sender,'mention',new.id,new.id::text,new.created_at);
 return new;
end$$;
create trigger bowen_app_mention_event after insert on bowen_private.friend_mentions
for each row execute function bowen_private.capture_app_mention_event();

-- Ensures an event cannot reveal blocked interactions or now-inaccessible resources.
create function bowen_private.app_event_visible(e bowen_private.app_events)
returns boolean language sql stable set search_path='' as $$
 select not bowen_private.app_event_pair_blocked(e.recipient,e.actor)
 and exists(select 1 from auth.users u join public.profiles p on p.id=u.id where u.id=e.actor and u.email_confirmed_at is not null and p.username is not null)
 and case e.kind
  when 'follow' then exists(select 1 from bowen_private.profile_follows f where f.follower=e.actor and f.followed=e.recipient)
  when 'dm' then exists (select 1 from bowen_private.dm_messages m join bowen_private.dm_threads t on t.id=m.thread_id
   where m.id=e.resource_id and m.sender_id=e.actor and e.recipient in (t.first_user,t.second_user)
    and m.created_at>=bowen_private.app_event_cutoff())
  when 'moment_like' then exists (select 1 from public.guestbook_likes l join public.guestbook_posts p on p.id=l.post_id
   where l.post_id=e.resource_id and l.user_id=e.actor and p.author_id=e.recipient
     and bowen_private.post_visible(p.id))
  when 'mention' then exists(select 1 from bowen_private.friend_mentions n where n.id=e.resource_id and n.recipient=e.recipient
   and bowen_private.post_visible(n.post_id))
  else false end
$$;
create function bowen_private.app_event_unread(e bowen_private.app_events)
returns boolean language sql stable set search_path='' as $$
 select e.read_at is null and case e.kind
   when 'dm' then exists(select 1 from bowen_private.dm_messages m join bowen_private.dm_threads t on t.id=m.thread_id
     where m.id=e.resource_id and m.seq>case when e.recipient=t.first_user then t.first_read_seq else t.second_read_seq end)
   when 'mention' then exists(select 1 from bowen_private.friend_mentions n where n.id=e.resource_id and n.read_at is null)
   else true end
$$;
revoke all on function bowen_private.app_event_cutoff(),bowen_private.app_event_pair_blocked(uuid,uuid),
 bowen_private.record_app_event(uuid,uuid,text,uuid,text,timestamptz),bowen_private.capture_app_dm_event(),
 bowen_private.capture_app_follow_event(),bowen_private.capture_app_like_event(),bowen_private.capture_app_mention_event(),
 bowen_private.app_event_visible(bowen_private.app_events),bowen_private.app_event_unread(bowen_private.app_events)
 from public,anon,authenticated,service_role;

create function public.bowen_app_events_op(op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare owner_id uuid:=auth.uid(); view_name text:=p->>'view'; payload jsonb; n int; unread_count bigint;
 cursor_time timestamptz; cursor_uuid uuid; cursor_handle text; cutoff timestamptz:=bowen_private.app_event_cutoff();
 dm_count bigint; follow_count bigint; moments_count bigint; selected uuid[]; before_text text:=p->>'before'; prior_text text:=p->>'prior'; stamp timestamptz:=statement_timestamp();
begin
 if owner_id is null or not exists(select 1 from auth.users u join public.profiles a on a.id=u.id
   where u.id=owner_id and u.email_confirmed_at is not null and a.username is not null)
 then return jsonb_build_object('status','login'); end if;
 if not coalesce(view_name in ('inbox','followers','moment_notices') and op in ('list','ack'),false)
 then return jsonb_build_object('status','invalid'); end if;
 if op='list' then
  if (before_text is null)<>(prior_text is null) then return jsonb_build_object('status','invalid'); end if;
  if before_text is not null then
   begin
    cursor_time=before_text::timestamptz;
    if not isfinite(cursor_time) then return jsonb_build_object('status','invalid'); end if;
    if view_name in ('inbox','moment_notices') then cursor_uuid=prior_text::uuid;
    elsif prior_text~'^[a-z0-9_]{3,32}$' then cursor_handle=prior_text;
    else return jsonb_build_object('status','invalid'); end if;
   exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
    return jsonb_build_object('status','invalid');
   end;
  end if;
 else
  if coalesce(jsonb_typeof(p->'ids'),'')<>'array' then return jsonb_build_object('status','invalid'); end if;
  if jsonb_array_length(p->'ids') not between 1 and 100 then return jsonb_build_object('status','invalid'); end if;
  if exists(select 1 from jsonb_array_elements_text(p->'ids') x(v) where
      x.v is null or x.v!~*'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$') then return jsonb_build_object('status','invalid'); end if;
  select array_agg(distinct x.v::uuid) into selected from jsonb_array_elements_text(p->'ids') x(v);
  -- For mentions, synchronize the original web unread count. DM read receipts
  -- still belong to opening/reading the actual conversation, not this generic inbox.
  if view_name in ('inbox','moment_notices') then
   update bowen_private.friend_mentions m set read_at=stamp where m.recipient=owner_id and m.read_at is null and exists(
     select 1 from bowen_private.app_events e where e.recipient=owner_id and e.kind='mention' and e.id=any(selected)
      and e.resource_id=m.id and e.created_at>=cutoff and bowen_private.app_event_visible(e));
  end if;
  update bowen_private.app_events e set read_at=stamp where e.recipient=owner_id and e.read_at is null
   and e.id=any(selected) and e.created_at>=cutoff and
    (view_name='inbox' or view_name='followers' and e.kind='follow'
     or view_name='moment_notices' and e.kind in ('moment_like','mention'))
   and bowen_private.app_event_visible(e);
 end if;
 select count(*) filter(where e.kind='dm'),count(*) filter(where e.kind='follow'),
        count(*) filter(where e.kind in ('moment_like','mention'))
  into dm_count,follow_count,moments_count from bowen_private.app_events e
  where e.recipient=owner_id and e.read_at is null and e.created_at>=cutoff
    and bowen_private.app_event_visible(e) and bowen_private.app_event_unread(e);
 unread_count=case view_name when 'followers' then follow_count when 'moment_notices' then moments_count
   else dm_count+follow_count+moments_count end;
 if op='ack' then return jsonb_build_object('status','ok','unread_count',unread_count); end if;

 if view_name='inbox' then
  select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc,q.id desc),'[]'::jsonb),count(*) into payload,n
   from (select e.id,e.kind as type,e.created_at,bowen_private.app_event_unread(e) as unread
    from bowen_private.app_events e
    where e.recipient=owner_id and e.created_at>=cutoff and bowen_private.app_event_visible(e)
     and (cursor_time is null or (e.created_at,e.id)<(cursor_time,cursor_uuid))
    order by e.created_at desc,e.id desc limit 31) q;
  return jsonb_build_object('status','ok','items',payload-30,'has_more',n>30,'unread_count',unread_count,
    'counts',jsonb_build_object('dm',dm_count,'follow',follow_count,'moments',moments_count));
 end if;
 if view_name='moment_notices' then
  select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc,q.id desc),'[]'::jsonb),count(*) into payload,n
   from (select e.id,e.kind as type,e.created_at,bowen_private.app_event_unread(e) as unread,
     actor.username,actor.nickname,g.id as post_id,coalesce(g.parent_id,g.id) as root_id
    from bowen_private.app_events e join public.profiles actor on actor.id=e.actor
    left join bowen_private.friend_mentions mention on e.kind='mention' and mention.id=e.resource_id
    join public.guestbook_posts g on g.id=case when e.kind='mention' then mention.post_id else e.resource_id end
    where e.recipient=owner_id and e.created_at>=cutoff and e.kind in ('moment_like','mention') and bowen_private.app_event_visible(e)
     and (cursor_time is null or (e.created_at,e.id)<(cursor_time,cursor_uuid))
    order by e.created_at desc,e.id desc limit 31) q;
  return jsonb_build_object('status','ok','items',payload-30,'has_more',n>30,'unread_count',unread_count);
 end if;

 select coalesce(jsonb_agg(to_jsonb(q) order by q.followed_at desc,q.username collate "C" desc),'[]'::jsonb),count(*) into payload,n
  from (select a.username,a.nickname,f.created_at as followed_at,e.id as event_id,
    (e.id is not null and e.read_at is null) as unread,(rec.follower is not null) as following,
    (rec.follower is not null) as friend, case when rec.follower is not null then t.id else null end as thread_id
   from bowen_private.profile_follows f join public.profiles a on a.id=f.follower and a.username is not null
   join auth.users u on u.id=a.id and u.email_confirmed_at is not null
   left join bowen_private.profile_follows rec on rec.follower=owner_id and rec.followed=f.follower
   left join bowen_private.dm_threads t on (t.first_user,t.second_user)=(least(owner_id,f.follower),greatest(owner_id,f.follower))
   left join bowen_private.app_events e on e.recipient=owner_id and e.kind='follow' and e.dedup_key=f.follower::text and e.created_at>=cutoff
   where f.followed=owner_id and not bowen_private.app_event_pair_blocked(owner_id,f.follower)
    and (cursor_time is null or (f.created_at,a.username collate "C")<(cursor_time,cursor_handle collate "C"))
   order by f.created_at desc,a.username collate "C" desc limit 31) q;
 return jsonb_build_object('status','ok','items',payload-30,'has_more',n>30,'unread_count',unread_count);
end$$;
revoke all on function public.bowen_app_events_op(text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_app_events_op(text,jsonb) to authenticated;

-- Separate from chat retention; not scheduled or invoked by this migration.
create function bowen_private.purge_app_events()
returns bigint language plpgsql set search_path='' as $$
declare removed bigint;
begin
 with expired as (select id from bowen_private.app_events where created_at<bowen_private.app_event_cutoff()
   order by created_at limit 10000 for update skip locked)
 delete from bowen_private.app_events e using expired x where e.id=x.id;
 get diagnostics removed=row_count;
 return removed;
end$$;
revoke all on function bowen_private.purge_app_events() from public,anon,authenticated,service_role;

commit;
