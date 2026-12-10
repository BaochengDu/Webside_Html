begin;

-- Staff share the same active queue, but opening it writes nothing and each
-- account tracks its own reads. Workflow state, not someone else's read, closes an item.
create table if not exists bowen_private.friend_staff_notice_reads (
  staff_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check(kind in ('friend_photo','album_photo','feedback')),
  subject_id uuid not null,
  read_at timestamptz not null default now(),
  primary key (staff_id,kind,subject_id)
);
alter table bowen_private.friend_staff_notice_reads enable row level security;
revoke all on bowen_private.friend_staff_notice_reads from public,anon,authenticated;

create or replace function bowen_private.friend_staff_queue()
returns table(kind text, subject_id uuid, post_id uuid, root_id uuid, nickname text, excerpt text, created_at timestamptz)
language sql stable set search_path='' as $$
  select 'friend_photo'::text,g.id,g.id,g.id,p.nickname,'有一条朋友圈图片待审核'::text,g.created_at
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
        p.nickname,left(g.body,100) as excerpt,n.created_at,(n.read_at is not null) as read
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
