begin;

create table bowen_private.profile_likes (
 target_id uuid not null references public.profiles(id) on delete cascade,
 actor_id uuid not null references public.profiles(id) on delete cascade,
 liked_at timestamptz not null default now(),
 primary key(target_id,actor_id),
 check(target_id<>actor_id)
);
alter table bowen_private.profile_likes enable row level security;
revoke all on bowen_private.profile_likes from public,anon,authenticated;
create index profile_likes_actor on bowen_private.profile_likes(actor_id);
create index social_profile_public_post_count on public.guestbook_posts(author_id)
  where parent_id is null and status='published';

create function public.bowen_social_profile_op(p_actor uuid,p_username text,p_like boolean default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare target uuid; handle text; label text;
begin
 if not exists(select 1 from public.profiles p join auth.users u on u.id=p.id
  where p.id=p_actor and u.email_confirmed_at is not null and p.username is not null)
  then return jsonb_build_object('status','login'); end if;
 if p_username is not null and p_username !~ '^[a-z0-9_]{3,32}$'
  then return jsonb_build_object('status','invalid'); end if;
 select p.id,p.username,p.nickname into target,handle,label from public.profiles p
 join auth.users u on u.id=p.id and u.email_confirmed_at is not null
 where (case when p_username is null then p.id=p_actor else p.username=p_username end);
 if not found then return jsonb_build_object('status','missing'); end if;
 if p_like is not null then
  if p_actor=target then return jsonb_build_object('status','self'); end if;
  if p_like then
   insert into bowen_private.profile_likes(target_id,actor_id) values(target,p_actor) on conflict do nothing;
  else
   delete from bowen_private.profile_likes l where l.target_id=target and l.actor_id=p_actor;
  end if;
 end if;
 return jsonb_build_object(
  'status','ok','username',handle,'nickname',label,
  'is_member',exists(select 1 from public.memberships m where m.user_id=target and m.revoked_at is null and m.active_from<=now() and m.expires_at>now()),
  'posts',(select count(*) from public.guestbook_posts g where g.author_id=target and g.parent_id is null and g.status='published'),
  'likes',(select count(*) from bowen_private.profile_likes l where l.target_id=target),
  'liked',exists(select 1 from bowen_private.profile_likes l where l.target_id=target and l.actor_id=p_actor),
  'self',target=p_actor);
end$$;
revoke all on function public.bowen_social_profile_op(uuid,text,boolean) from public,anon,authenticated;
grant execute on function public.bowen_social_profile_op(uuid,text,boolean) to service_role;
commit;
