begin;

-- Route every new post through the RPC, including old clients; disallow direct inserts
-- that would otherwise bypass review. Already published posts and replies are unchanged.
revoke insert(parent_id,body) on public.guestbook_posts from authenticated;

create or replace function public.bowen_friends_post(p_id uuid,p_parent uuid,p_body text)
returns text language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); msg text:=btrim(p_body); next_status text;
begin
 if not exists(select 1 from auth.users u join public.profiles p on p.id=u.id where u.id=actor and u.email_confirmed_at is not null and p.username is not null) then return 'login'; end if;
 if p_id is null or msg is null or char_length(msg) not between 1 and 1000 or p_parent=p_id then return 'invalid'; end if;
 if p_parent is not null and not bowen_private.root_visible(p_parent) then return 'gone'; end if;
 perform pg_advisory_xact_lock(hashtextextended('bowen-friends-post:'||actor::text,0));
 select g.status into next_status from public.guestbook_posts g where g.id=p_id and g.author_id=actor
   and not g.has_media and g.parent_id is not distinct from p_parent and g.body=msg;
 if found then
   return case next_status when 'published' then 'posted' when 'pending' then 'pending' else 'invalid' end;
 end if;
 if (select count(*) from public.guestbook_posts g where g.author_id=actor and g.created_at>=now()-interval '1 minute')>=5 then return 'limited'; end if;
 next_status := case when p_parent is not null or exists (
   select 1 from public.profiles p where p.id=actor and p.role in ('admin','owner')
 ) then 'published' else 'pending' end;
 insert into public.guestbook_posts(id,author_id,parent_id,body,status) values(p_id,actor,p_parent,msg,next_status)
 on conflict(id) do nothing;
 if found then return case next_status when 'published' then 'posted' else 'pending' end; end if;
 return 'invalid';
end;
$$;
revoke all on function public.bowen_friends_post(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.bowen_friends_post(uuid,uuid,text) to authenticated;


create index if not exists guestbook_pending_root_queue
  on public.guestbook_posts(created_at,id) where parent_id is null and media_ready and status='pending';

create or replace function public.bowen_moments_moderation(op text, actor uuid, p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare post_id uuid; verdict text; since_time timestamptz; since_id uuid; batch jsonb;
begin
 if actor is null or not exists(
   select 1 from auth.users u join public.profiles x on x.id=u.id
   where x.id=actor and u.email_confirmed_at is not null and x.username is not null
 ) then return '{"status":"login"}'::jsonb; end if;
 if not exists(select 1 from public.profiles x where x.id=actor and x.role in ('owner','admin')) then
   return '{"status":"denied"}'::jsonb;
 end if;
 if op='access' then return '{"status":"ok"}'::jsonb; end if;
 if op='list' then
   since_time := (p->>'before')::timestamptz; since_id := (p->>'prior')::uuid;
   if (since_time is null) <> (since_id is null) then return '{"status":"invalid"}'::jsonb; end if;
   select coalesce(jsonb_agg(
      bowen_private.friend_post_payload(q.id,actor)||jsonb_build_object('username',q.username)
      order by q.created_at desc,q.id desc
   ),'[]'::jsonb) into batch from (
      select g.id,g.created_at,x.username from public.guestbook_posts g
      join public.profiles x on x.id=g.author_id
      where g.parent_id is null and g.status='pending' and g.media_ready
        and (since_time is null or (g.created_at,g.id)<(since_time,since_id))
      order by g.created_at desc,g.id desc limit 21
   ) q;
   return jsonb_build_object('status','ok','items',case when jsonb_array_length(batch)>20 then batch-20 else batch end,'has_more',jsonb_array_length(batch)>20);
 end if;
 if op='review' then
   post_id := (p->>'id')::uuid;
   verdict := p->>'status';
   if post_id is null or not coalesce(verdict in ('published','rejected'),false) then
     return '{"status":"invalid"}'::jsonb;
   end if;
   update public.guestbook_posts g set status=verdict
     where g.id=post_id and g.parent_id is null and g.status='pending' and g.media_ready;
   if not found then return '{"status":"gone"}'::jsonb; end if;
   update public.photos f set status=case when verdict='published' then 'published' else 'hidden' end
     where f.source_post_id=post_id;
   return '{"status":"ok"}'::jsonb;
 end if;
 return '{"status":"invalid"}'::jsonb;
end;
$$;
revoke all on function public.bowen_moments_moderation(text,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.bowen_moments_moderation(text,uuid,jsonb) to service_role;

-- Existing staff notification type stays compatible with installed clients.
create or replace function bowen_private.friend_staff_queue()
returns table(kind text, subject_id uuid, post_id uuid, root_id uuid, nickname text, excerpt text, created_at timestamptz)
language sql stable set search_path='' as $$
 select 'friend_photo'::text,g.id,g.id,g.id,p.nickname,'有一条朋友圈动态待审核'::text,g.created_at
 from public.guestbook_posts g join public.profiles p on p.id=g.author_id
 where g.parent_id is null and g.status='pending' and g.media_ready
 union all
 select 'album_photo'::text,a.id,null::uuid,null::uuid,p.nickname,left(a.title,100),a.uploaded_at
 from public.photos a join public.profiles p on p.id=a.uploader_id where a.status='pending' and a.ready and a.source_post_id is null
 union all
 select 'feedback'::text,f.id,null::uuid,null::uuid,p.nickname,left(f.subject,100),f.created_at
 from public.feedback f join public.profiles p on p.id=f.reporter_id where f.status='new';
$$;
revoke all on function bowen_private.friend_staff_queue() from public,anon,authenticated;

commit;
