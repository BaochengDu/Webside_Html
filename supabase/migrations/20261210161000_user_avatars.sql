begin;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('bowen-user-avatars','bowen-user-avatars',false,75000,array['image/jpeg'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,
 allowed_mime_types=excluded.allowed_mime_types;

create table bowen_private.user_avatar_uploads (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 last_attempt_at timestamptz not null
);
alter table bowen_private.user_avatar_uploads enable row level security;
revoke all on bowen_private.user_avatar_uploads from public,anon,authenticated;

create function public.bowen_user_avatar_op(p_op text,p_actor uuid,p_username text default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare target uuid; last_try timestamptz; t timestamptz:=clock_timestamp();
begin
 if not exists(select 1 from public.profiles p join auth.users u on u.id=p.id
  where p.id=p_actor and u.email_confirmed_at is not null and p.username is not null)
  then return jsonb_build_object('status','login'); end if;

 if p_op='get' then
  if p_username is not null and p_username !~ '^[a-z0-9_]{3,32}$'
   then return jsonb_build_object('status','invalid'); end if;
  select p.id into target from public.profiles p join auth.users u on u.id=p.id
   where u.email_confirmed_at is not null and p.username is not null
   and (case when p_username is null then p.id=p_actor else p.username=p_username end);
  if not found then return jsonb_build_object('status','missing'); end if;
  return jsonb_build_object('status','ok','key',target::text||'.jpg');
 end if;

 if p_op='reserve' and p_username is null then
  perform pg_advisory_xact_lock(17110731);
  select a.last_attempt_at into last_try from bowen_private.user_avatar_uploads a where a.user_id=p_actor;
  if last_try>t-interval '45 seconds' then return jsonb_build_object('status','limited'); end if;
  -- Reserve no more than 75 MB in aggregate; there is one fixed object per user.
  if not exists(select 1 from storage.objects o where o.bucket_id='bowen-user-avatars' and o.name=p_actor::text||'.jpg')
   and (
    (select count(*) from storage.objects o where o.bucket_id='bowen-user-avatars')
    +(select count(*) from bowen_private.user_avatar_uploads a where a.last_attempt_at>t-interval '45 seconds'
      and not exists(select 1 from storage.objects o where o.bucket_id='bowen-user-avatars' and o.name=a.user_id::text||'.jpg'))
   )>=1000 then return jsonb_build_object('status','capacity'); end if;
  insert into bowen_private.user_avatar_uploads(user_id,last_attempt_at) values(p_actor,t)
   on conflict(user_id) do update set last_attempt_at=excluded.last_attempt_at;
  return jsonb_build_object('status','ok','key',p_actor::text||'.jpg');
 end if;
 return jsonb_build_object('status','invalid');
end$$;
revoke all on function public.bowen_user_avatar_op(text,uuid,text) from public,anon,authenticated;
grant execute on function public.bowen_user_avatar_op(text,uuid,text) to service_role;
commit;
