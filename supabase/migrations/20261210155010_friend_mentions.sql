begin;

create table if not exists bowen_private.friend_mentions (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.guestbook_posts(id) on delete cascade,
  recipient uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (post_id,recipient)
);
create index if not exists friend_mentions_recent
  on bowen_private.friend_mentions (recipient, created_at desc, id desc);
create index if not exists friend_mentions_unread
  on bowen_private.friend_mentions (recipient) where read_at is null;
alter table bowen_private.friend_mentions enable row level security;
revoke all on bowen_private.friend_mentions from public,anon,authenticated;

create or replace function bowen_private.notify_friend_mentions()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if new.status <> 'published' then return new; end if;
  if tg_op='UPDATE' then
    if old.status='published' then return new; end if;
  end if;
  if new.parent_id is not null and not bowen_private.root_visible(new.parent_id) then return new; end if;
  insert into bowen_private.friend_mentions (post_id,recipient)
    select new.id,p.id
    from (
      select lower(m.parts[1]) as username
      from regexp_matches(new.body,'(?<![A-Za-z0-9_@.+%-])@([A-Za-z0-9_]{3,32})(?![A-Za-z0-9_])','g') with ordinality as m(parts,sort_no)
      group by lower(m.parts[1]) order by min(m.sort_no) limit 10
    ) names
    join public.profiles p on p.username=names.username
    join auth.users u on u.id=p.id and u.email_confirmed_at is not null
    where p.id<>new.author_id
  on conflict(post_id,recipient) do nothing;
  return new;
end;
$$;
revoke all on function bowen_private.notify_friend_mentions() from public,anon,authenticated;
drop trigger if exists bowen_notify_friend_mentions on public.guestbook_posts;
create trigger bowen_notify_friend_mentions after insert or update of status on public.guestbook_posts
for each row execute function bowen_private.notify_friend_mentions();

create or replace function public.bowen_friend_notices(p_action text,p_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); unread_count bigint; notice_items jsonb;
begin
  if actor is null or not exists(
    select 1 from auth.users u join public.profiles p on p.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and p.username is not null
  ) then return jsonb_build_object('status','login'); end if;
  if not coalesce(p_action in ('summary','list','read','read_all'),false)
     or (p_action='read' and p_id is null) then
    return jsonb_build_object('status','invalid');
  end if;
  if p_action in ('read','read_all') then
    update bowen_private.friend_mentions n set read_at=now()
      where n.recipient=actor and n.read_at is null
        and (p_action='read_all' or n.id=p_id) and bowen_private.post_visible(n.post_id);
  end if;
  select count(*) into unread_count from bowen_private.friend_mentions n
    where n.recipient=actor and n.read_at is null and bowen_private.post_visible(n.post_id);

  if p_action='list' then
    select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc,q.id desc),'[]'::jsonb) into notice_items from (
      select n.id,n.post_id,coalesce(g.parent_id,g.id) as root_id,p.nickname,
        left(g.body,100) as excerpt,n.created_at,(n.read_at is not null) as read
      from bowen_private.friend_mentions n
      join public.guestbook_posts g on g.id=n.post_id
      join public.profiles p on p.id=g.author_id
      where n.recipient=actor and bowen_private.post_visible(n.post_id)
      order by n.created_at desc,n.id desc limit 30
    ) q;
    return jsonb_build_object('status','ok','unread',unread_count,'items',notice_items);
  end if;
  return jsonb_build_object('status','ok','unread',unread_count);
end;
$$;
revoke all on function public.bowen_friend_notices(text,uuid) from public,anon,authenticated;
grant execute on function public.bowen_friend_notices(text,uuid) to authenticated;

commit;
