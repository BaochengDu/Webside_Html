create index if not exists guestbook_by_author_recent on public.guestbook_posts(author_id,created_at desc);
create index if not exists guestbook_feed_cursor on public.guestbook_posts(parent_id,created_at desc,id desc) where status='published';

-- Reads go through a public projection and writes through the checked functions below.
revoke select on public.guestbook_posts from anon,authenticated;
revoke insert(parent_id,body) on public.guestbook_posts from authenticated;
revoke insert(post_id),select,delete on public.guestbook_likes from authenticated;

create table if not exists bowen_private.friend_reaction_windows (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  minute_start timestamptz not null, attempts integer not null check(attempts between 1 and 40)
);
alter table bowen_private.friend_reaction_windows enable row level security;
revoke all on bowen_private.friend_reaction_windows from public,anon,authenticated;

create or replace function public.bowen_friends_feed(p_parent uuid,p_before timestamptz,p_before_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 with base as (
  select g.id,p.nickname,g.body,g.created_at,
   (select count(*) from public.guestbook_likes l where l.post_id=g.id) likes,
   exists(select 1 from public.guestbook_likes l where l.post_id=g.id and l.user_id=auth.uid()) liked,
   (case when p_parent is null then (select count(*) from public.guestbook_posts r where r.parent_id=g.id and r.status='published') else 0 end) replies
  from public.guestbook_posts g join public.profiles p on p.id=g.author_id
  where g.parent_id is not distinct from p_parent and g.status='published'
    and (p_parent is null or bowen_private.root_visible(p_parent))
    and (p_before is null or (g.created_at,g.id)<(p_before,p_before_id))
  order by g.created_at desc,g.id desc limit 13
 ), rows as (select * from base order by created_at desc,id desc limit 12)
 select jsonb_build_object(
   'signed_in',exists(select 1 from auth.users u join public.profiles p on p.id=u.id where u.id=auth.uid() and u.email_confirmed_at is not null and p.username is not null),
   'items',coalesce((select jsonb_agg(to_jsonb(rows) order by created_at desc,id desc) from rows),'[]'::jsonb),
   'has_more',(select count(*)>12 from base)
 );
$$;
revoke all on function public.bowen_friends_feed(uuid,timestamptz,uuid) from public;
grant execute on function public.bowen_friends_feed(uuid,timestamptz,uuid) to anon,authenticated;

create or replace function public.bowen_friends_post(p_id uuid,p_parent uuid,p_body text)
returns text language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); msg text:=btrim(p_body);
begin
 if not exists(select 1 from auth.users u join public.profiles p on p.id=u.id where u.id=actor and u.email_confirmed_at is not null and p.username is not null) then return 'login'; end if;
 if p_id is null or msg is null or char_length(msg) not between 1 and 1000 or p_parent=p_id then return 'invalid'; end if;
 if p_parent is not null and not bowen_private.root_visible(p_parent) then return 'gone'; end if;
 perform pg_advisory_xact_lock(hashtextextended('bowen-friends-post:'||actor::text,0));
 if exists(select 1 from public.guestbook_posts g where g.id=p_id and g.author_id=actor and g.status='published'
   and g.parent_id is not distinct from p_parent and g.body=msg) then return 'posted'; end if;
 if (select count(*) from public.guestbook_posts g where g.author_id=actor and g.created_at>=now()-interval '1 minute')>=5 then return 'limited'; end if;
 insert into public.guestbook_posts(id,author_id,parent_id,body) values(p_id,actor,p_parent,msg) on conflict(id) do nothing;
 if found then return 'posted'; end if;
 return 'invalid';
end;
$$;
revoke all on function public.bowen_friends_post(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.bowen_friends_post(uuid,uuid,text) to authenticated;

create or replace function public.bowen_friends_like(p_id uuid,p_on boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); t timestamptz:=date_trunc('minute',clock_timestamp());
begin
 if not exists(select 1 from auth.users u join public.profiles p on p.id=u.id where u.id=actor and u.email_confirmed_at is not null and p.username is not null) then return jsonb_build_object('status','login'); end if;
 if p_id is null or p_on is null or not bowen_private.post_visible(p_id) then return jsonb_build_object('status','gone'); end if;
 insert into bowen_private.friend_reaction_windows as w(user_id,minute_start,attempts) values(actor,t,1)
 on conflict(user_id) do update set minute_start=t,attempts=case when w.minute_start=t then w.attempts+1 else 1 end
 where w.minute_start<t or (w.minute_start=t and w.attempts<40);
 if not found then return jsonb_build_object('status','limited'); end if;
 if p_on then
  insert into public.guestbook_likes(post_id,user_id) values(p_id,actor) on conflict do nothing;
 else
  delete from public.guestbook_likes where post_id=p_id and user_id=actor;
 end if;
 return jsonb_build_object('status','ok','liked',p_on,'likes',(select count(*) from public.guestbook_likes l where l.post_id=p_id));
end;
$$;
revoke all on function public.bowen_friends_like(uuid,boolean) from public,anon,authenticated;
grant execute on function public.bowen_friends_like(uuid,boolean) to authenticated;
