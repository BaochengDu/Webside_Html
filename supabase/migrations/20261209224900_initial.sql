begin;

-- Supabase Auth owns credentials and verified email. Only business data below.
create schema if not exists bowen_private;
revoke all on schema bowen_private from public;
grant usage on schema bowen_private to authenticated, anon;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique check (username ~ '^[a-z0-9_]{3,32}$'),
  nickname text not null default '新用户' check (char_length(btrim(nickname)) between 1 and 40),
  role text not null default 'user' check (role in ('user','admin')),
  cloud_chat_opt_in boolean not null default false,
  created_at timestamptz not null default now()
);
create function bowen_private.create_profile() returns trigger
  language plpgsql security definer set search_path = ''
as $$begin
  insert into public.profiles (id) values (new.id) on conflict do nothing;
  return new;
end$$;
revoke all on function bowen_private.create_profile() from public, anon, authenticated;
create trigger bowen_create_profile after insert on auth.users
  for each row execute function bowen_private.create_profile();
insert into public.profiles(id) select id from auth.users on conflict do nothing;

create table public.memberships (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  active_from timestamptz not null default now(),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  check (expires_at > active_from)
);
create function bowen_private.is_admin() returns boolean
  language sql stable security definer set search_path = ''
as $$select exists (select 1 from public.profiles
  where id = (select auth.uid()) and role = 'admin')$$;
create function bowen_private.is_member() returns boolean
  language sql stable security definer set search_path = ''
as $$select exists (select 1 from public.memberships
  where user_id = (select auth.uid()) and revoked_at is null
    and active_from <= now() and expires_at > now())$$;
create function bowen_private.can_sync() returns boolean
  language sql stable security definer set search_path = ''
as $$select bowen_private.is_member() and exists (
  select 1 from public.profiles where id = (select auth.uid()) and cloud_chat_opt_in
)$$;
revoke all on function bowen_private.is_admin(), bowen_private.is_member(), bowen_private.can_sync() from public;
grant execute on function bowen_private.is_admin() to anon, authenticated;
grant execute on function bowen_private.is_member(), bowen_private.can_sync() to authenticated;

create table public.game_scores (
  user_id uuid not null references public.profiles(id) on delete cascade,
  game_key text not null check (game_key ~ '^[a-z][a-z0-9_-]{0,31}$'),
  score integer not null check (score >= 0),
  achieved_at timestamptz not null default now(),
  primary key (user_id, game_key)
);
create index game_scores_ranking on public.game_scores(game_key, score desc, achieved_at, user_id);
-- Trusted server only. Scores are recreational; server must validate game key and rate-limit.
create function public.bowen_record_score(p_user uuid, p_game text, p_score integer)
returns void language sql set search_path = ''
as $$insert into public.game_scores (user_id, game_key, score) values (p_user, p_game, p_score)
on conflict (user_id, game_key) do update set score = excluded.score, achieved_at = now()
where excluded.score > game_scores.score$$;
revoke all on function public.bowen_record_score(uuid,text,integer) from public, anon, authenticated;
grant execute on function public.bowen_record_score(uuid,text,integer) to service_role;
create function public.bowen_leaderboard(p_game text, p_limit integer default 20)
returns table (rank bigint, nickname text, score integer, achieved_at timestamptz)
language sql stable security definer set search_path = ''
as $$select row_number() over (order by s.score desc, s.achieved_at, s.user_id),
  p.nickname, s.score, s.achieved_at from public.game_scores s
join public.profiles p on p.id = s.user_id
where s.game_key = p_game order by s.score desc, s.achieved_at, s.user_id
limit least(greatest(coalesce(p_limit,20),1),100)$$;
revoke all on function public.bowen_leaderboard(text,integer) from public;
grant execute on function public.bowen_leaderboard(text,integer) to anon, authenticated;

create table public.chat_threads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  title text not null default '新对话' check (char_length(btrim(title)) between 1 and 100),
  created_at timestamptz not null default now(),
  unique(id,user_id)
);
create index chat_threads_user on public.chat_threads(user_id,created_at desc);
create table public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null,
  user_id uuid not null default auth.uid(),
  speaker text not null check (speaker in ('user','assistant')),
  content text not null check (char_length(btrim(content)) between 1 and 20000),
  created_at timestamptz not null default now(),
  foreign key(thread_id,user_id) references public.chat_threads(id,user_id) on delete cascade
);
create index chat_messages_order on public.chat_messages(thread_id,created_at,id);

create table public.guestbook_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  parent_id uuid references public.guestbook_posts(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  status text not null default 'published' check (status in ('published','hidden')),
  created_at timestamptz not null default now(),
  check (parent_id is distinct from id)
);
create index guestbook_posts_order on public.guestbook_posts(parent_id,created_at desc);
create function bowen_private.root_visible(p_id uuid) returns boolean
  language sql stable security definer set search_path = ''
as $$select exists (select 1 from public.guestbook_posts
  where id=p_id and parent_id is null and status='published')$$;
create function bowen_private.post_visible(p_id uuid) returns boolean
  language sql stable security definer set search_path = ''
as $$select exists (select 1 from public.guestbook_posts
  where id=p_id and status='published'
    and (parent_id is null or bowen_private.root_visible(parent_id)))$$;
revoke all on function bowen_private.root_visible(uuid), bowen_private.post_visible(uuid) from public;
grant execute on function bowen_private.root_visible(uuid), bowen_private.post_visible(uuid) to anon, authenticated;

create table public.guestbook_likes (
  post_id uuid not null references public.guestbook_posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(post_id,user_id)
);
create index guestbook_likes_user on public.guestbook_likes(user_id);
create function public.bowen_guestbook(p_parent uuid default null, p_limit integer default 20)
returns table (id uuid, nickname text, body text, created_at timestamptz, likes bigint, liked_by_me boolean)
language sql stable security definer set search_path = ''
as $$select g.id, p.nickname, g.body, g.created_at,
 (select count(*) from public.guestbook_likes l where l.post_id=g.id),
 exists(select 1 from public.guestbook_likes l where l.post_id=g.id and l.user_id=(select auth.uid()))
 from public.guestbook_posts g join public.profiles p on g.author_id=p.id
 where g.parent_id is not distinct from p_parent and g.status='published'
   and (p_parent is null or bowen_private.root_visible(p_parent))
 order by g.created_at desc,g.id limit least(greatest(coalesce(p_limit,20),1),100)$$;
revoke all on function public.bowen_guestbook(uuid,integer) from public;
grant execute on function public.bowen_guestbook(uuid,integer) to anon, authenticated;

create table public.albums (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid default auth.uid() references public.profiles(id) on delete set null,
  title text not null check (char_length(btrim(title)) between 1 and 80),
  visibility text not null default 'private' check (visibility in ('private','public')),
  is_submission boolean not null default false,
  created_at timestamptz not null default now()
);
create unique index albums_single_submission on public.albums(is_submission) where is_submission;
insert into public.albums(id,creator_id,title,visibility,is_submission)
values ('00000000-0000-4000-8000-000000000001', null,'投稿相册','public',true);

create table public.photos (
  id uuid primary key default gen_random_uuid(),
  album_id uuid not null references public.albums(id) on delete restrict,
  uploader_id uuid not null default auth.uid() references public.profiles(id) on delete restrict,
  object_key text not null unique check (char_length(object_key) between 1 and 300),
  mime_type text not null check (mime_type in ('image/jpeg','image/png','image/webp')),
  size_bytes integer not null check (size_bytes between 1 and 5242880),
  caption text not null default '' check (char_length(caption) <= 250),
  status text not null default 'pending' check (status in ('pending','published','hidden')),
  uploaded_at timestamptz not null default now()
);
create index photos_album_order on public.photos(album_id,status,uploaded_at desc);
create index photos_uploader on public.photos(uploader_id);
create function bowen_private.keep_photo_uploader() returns trigger language plpgsql set search_path = ''
as $$begin
  if new.uploader_id is distinct from old.uploader_id or new.uploaded_at is distinct from old.uploaded_at then
    raise exception 'photo provenance cannot be edited';
  end if;
  return new;
end$$;
revoke all on function bowen_private.keep_photo_uploader() from public, anon, authenticated;
create trigger photos_keep_uploader before update on public.photos
  for each row execute function bowen_private.keep_photo_uploader();

alter table public.profiles enable row level security;
alter table public.memberships enable row level security;
alter table public.game_scores enable row level security;
alter table public.chat_threads enable row level security;
alter table public.chat_messages enable row level security;
alter table public.guestbook_posts enable row level security;
alter table public.guestbook_likes enable row level security;
alter table public.albums enable row level security;
alter table public.photos enable row level security;
revoke all on public.profiles, public.memberships, public.game_scores, public.chat_threads, public.chat_messages,
  public.guestbook_posts, public.guestbook_likes, public.albums, public.photos from public, anon, authenticated;
grant all on public.profiles, public.memberships, public.game_scores, public.chat_threads, public.chat_messages,
  public.guestbook_posts, public.guestbook_likes, public.albums, public.photos to service_role;

grant select on public.profiles, public.memberships, public.game_scores to authenticated;
grant update(username,nickname,cloud_chat_opt_in) on public.profiles to authenticated;
create policy profile_self on public.profiles for select to authenticated using (id=(select auth.uid()));
create policy profile_edit_self on public.profiles for update to authenticated using (id=(select auth.uid())) with check (id=(select auth.uid()));
create policy membership_self on public.memberships for select to authenticated using (user_id=(select auth.uid()));
create policy score_self on public.game_scores for select to authenticated using (user_id=(select auth.uid()));

grant select,delete on public.chat_threads, public.chat_messages to authenticated;
grant insert(id,title), update(title) on public.chat_threads to authenticated;
grant insert(id,thread_id,speaker,content) on public.chat_messages to authenticated;
create policy thread_read on public.chat_threads for select to authenticated using (user_id=(select auth.uid()));
create policy thread_add on public.chat_threads for insert to authenticated with check (user_id=(select auth.uid()) and (select bowen_private.can_sync()));
create policy thread_edit on public.chat_threads for update to authenticated using (user_id=(select auth.uid()) and (select bowen_private.can_sync())) with check (user_id=(select auth.uid()) and (select bowen_private.can_sync()));
create policy thread_delete on public.chat_threads for delete to authenticated using (user_id=(select auth.uid()));
create policy message_read on public.chat_messages for select to authenticated using (user_id=(select auth.uid()));
create policy message_add on public.chat_messages for insert to authenticated with check (user_id=(select auth.uid()) and (select bowen_private.can_sync()));
create policy message_delete on public.chat_messages for delete to authenticated using (user_id=(select auth.uid()));

grant select on public.guestbook_posts to anon,authenticated;
grant insert(parent_id,body), update(status) on public.guestbook_posts to authenticated;
grant select,delete on public.guestbook_likes to authenticated;
grant insert(post_id) on public.guestbook_likes to authenticated;
create policy guestbook_public on public.guestbook_posts for select to anon,authenticated
  using ((status='published' and (parent_id is null or bowen_private.root_visible(parent_id))) or (select bowen_private.is_admin()));
create policy guestbook_publish on public.guestbook_posts for insert to authenticated
  with check (author_id=(select auth.uid()) and status='published' and (parent_id is null or bowen_private.root_visible(parent_id)));
create policy guestbook_moderate on public.guestbook_posts for update to authenticated
  using ((select bowen_private.is_admin())) with check ((select bowen_private.is_admin()));
create policy like_self on public.guestbook_likes for select to authenticated using (user_id=(select auth.uid()));
create policy like_add on public.guestbook_likes for insert to authenticated
  with check (user_id=(select auth.uid()) and bowen_private.post_visible(post_id));
create policy like_remove on public.guestbook_likes for delete to authenticated using (user_id=(select auth.uid()));

grant select on public.albums to anon,authenticated;
grant insert(title,visibility), update(title,visibility) on public.albums to authenticated;
create policy album_read on public.albums for select to anon,authenticated
  using (visibility='public' or creator_id=(select auth.uid()) or (select bowen_private.is_admin()));
create policy album_add on public.albums for insert to authenticated
  with check (creator_id=(select auth.uid()) and not is_submission and ((select bowen_private.is_member()) or (select bowen_private.is_admin())));
create policy album_edit on public.albums for update to authenticated
  using (not is_submission and (creator_id=(select auth.uid()) or (select bowen_private.is_admin())))
  with check (not is_submission and (creator_id=(select auth.uid()) or (select bowen_private.is_admin())));

-- Do not grant object storage credentials to clients. The upload endpoint
-- must verify the caller, target album and real image bytes, then write the
-- private object and its pending row. Publish/delete via moderated endpoints.
grant select on public.photos to anon,authenticated;
create policy photo_read on public.photos for select to anon,authenticated
  using (uploader_id=(select auth.uid()) or (select bowen_private.is_admin()) or (
    status='published' and exists(select 1 from public.albums a where a.id=album_id
      and (a.visibility='public' or a.creator_id=(select auth.uid())))
  ));

commit;
