begin;
create or replace function public.bowen_friends_feed(p_parent uuid,p_before timestamptz,p_before_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 with base as (
  select g.id,p.nickname,case when auth.uid() is not null then p.username end as username,g.body,g.created_at,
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

create or replace function bowen_private.friend_post_payload(pid uuid, actor uuid)
returns jsonb language sql stable security definer set search_path='' as $$
select jsonb_build_object('id',g.id,'body',g.body,'created_at',g.created_at,'nickname',u.nickname,'username',case when actor is not null then u.username end,
 'likes',(select count(*) from public.guestbook_likes l where l.post_id=g.id),
 'liked',exists(select 1 from public.guestbook_likes l where l.post_id=g.id and l.user_id=actor),
 'replies',(select count(*) from public.guestbook_posts r where r.parent_id=g.id and r.status='published'),
 'status',g.status,'photos',coalesce((select jsonb_agg(jsonb_build_object('id',f.id) order by f.uploaded_at,f.id)
 from public.photos f where f.source_post_id=g.id and f.ready),'[]'::jsonb))
from public.guestbook_posts g join public.profiles u on u.id=g.author_id where g.id=pid
$$;
revoke all on function bowen_private.friend_post_payload(uuid,uuid) from public,anon,authenticated;

create or replace function public.bowen_leaderboard_with_profiles(p_game text,p_limit integer default 20)
returns table(rank bigint,nickname text,score integer,username text)
language sql stable security definer set search_path='' as $$
 select row_number() over (order by s.score desc,s.achieved_at,s.user_id),p.nickname,s.score,
   case when auth.uid() is not null then p.username end
 from public.game_scores s join public.profiles p on p.id=s.user_id
 where s.game_key=p_game
 order by s.score desc,s.achieved_at,s.user_id limit least(greatest(coalesce(p_limit,20),1),100)
$$;
revoke all on function public.bowen_leaderboard_with_profiles(text,integer) from public;
grant execute on function public.bowen_leaderboard_with_profiles(text,integer) to anon, authenticated;
create or replace function public.bowen_friend_notices_v2(p_action text,p_id uuid,p_kind text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); has_staff boolean; unread_count bigint; staff_unread bigint:=0;
  notice_items jsonb:='[]'; staff_items jsonb:='[]'; sorted_items jsonb;
begin
  if actor is null or not exists(
    select 1 from auth.users u join public.profiles p on p.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and p.username is not null
  ) then return jsonb_build_object('status','login'); end if;
  has_staff:=coalesce(bowen_private.is_admin(),false);
  if not coalesce(p_action in ('summary','list','read','read_all'),false)
     or (p_action='read' and p_id is null)
     or (p_kind is not null and p_kind not in ('mention','friend_photo','album_photo','feedback')) then
    return jsonb_build_object('status','invalid');
  end if;
  if not has_staff and p_action in ('read','read_all') and p_kind is not null and p_kind<>'mention' then
    return jsonb_build_object('status','denied');
  end if;
  if p_action in ('read','read_all') and (p_kind is null or p_kind='mention') then
    update bowen_private.friend_mentions n set read_at=now()
      where n.recipient=actor and n.read_at is null
        and (p_action='read_all' or n.id=p_id) and bowen_private.post_visible(n.post_id);
  end if;
  select count(*) into unread_count from bowen_private.friend_mentions n
    where n.recipient=actor and n.read_at is null and bowen_private.post_visible(n.post_id);
  if has_staff then
    if p_action='read_all' or (p_action='read' and p_kind is not null and p_kind<>'mention') then
      insert into bowen_private.friend_staff_notice_reads (staff_id,kind,subject_id)
        select actor,q.kind,q.subject_id from bowen_private.friend_staff_queue() q
          where (p_kind is null or p_kind=q.kind) and (p_action='read_all' or q.subject_id=p_id)
        on conflict (staff_id,kind,subject_id) do nothing;
    end if;
    select count(*) into staff_unread from bowen_private.friend_staff_queue() q
      where not exists(select 1 from bowen_private.friend_staff_notice_reads r
        where r.staff_id=actor and r.kind=q.kind and r.subject_id=q.subject_id);
  end if;
  if p_action='list' then
    select coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) into notice_items from (
      select 'mention' as kind,n.id,n.post_id as target_id,n.post_id,coalesce(g.parent_id,g.id) as root_id,
        p.nickname,p.username,left(g.body,100) as excerpt,n.created_at,(n.read_at is not null) as read
      from bowen_private.friend_mentions n
      join public.guestbook_posts g on g.id=n.post_id
      join public.profiles p on p.id=g.author_id
      where n.recipient=actor and bowen_private.post_visible(n.post_id)
      order by n.created_at desc,n.id desc limit 30
    ) q;
    if has_staff then
      select coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) into staff_items from (
        select a.kind,a.subject_id as id,a.subject_id as target_id,a.post_id,a.root_id,a.nickname,a.excerpt,a.created_at,
          exists(select 1 from bowen_private.friend_staff_notice_reads r
            where r.staff_id=actor and r.kind=a.kind and r.subject_id=a.subject_id) as read
        from bowen_private.friend_staff_queue() a
        order by a.created_at desc,a.subject_id desc limit 30
      ) q;
    end if;
    select coalesce(jsonb_agg(s.item order by s.created desc,s.id desc,s.kind),'[]'::jsonb) into sorted_items from (
      select e.item,(e.item->>'created_at')::timestamptz as created,e.item->>'id' as id,e.item->>'kind' as kind
      from jsonb_array_elements(notice_items||staff_items) e(item)
      order by created desc,id desc,kind limit 30
    ) s;
    return jsonb_build_object('status','ok','unread',unread_count+staff_unread,'items',sorted_items);
  end if;
  return jsonb_build_object('status','ok','unread',unread_count+staff_unread);
end;
$$;
revoke all on function public.bowen_friend_notices_v2(text,uuid,text) from public,anon,authenticated;
grant execute on function public.bowen_friend_notices_v2(text,uuid,text) to authenticated;

commit;
select to_regprocedure('public.bowen_leaderboard_with_profiles(text,integer)') is not null as profile_links_ready;
