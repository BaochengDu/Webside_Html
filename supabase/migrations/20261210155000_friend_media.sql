begin;

alter table public.guestbook_posts
 add column has_media boolean not null default false,
 add column media_ready boolean not null default true;
alter table public.guestbook_posts drop constraint guestbook_posts_status_check, drop constraint guestbook_posts_body_check;
alter table public.guestbook_posts
 add constraint guestbook_posts_status_check check (status in ('published','hidden','pending','rejected')),
 add constraint guestbook_posts_media_root check (not has_media or parent_id is null),
 add constraint guestbook_posts_body_check check (char_length(btrim(body)) between (case when has_media then 0 else 1 end) and 2000),
 add constraint guestbook_posts_unready check (media_ready or (has_media and status='pending'));
alter table public.albums add column is_friends boolean not null default false;
alter table public.albums add constraint albums_friends_type check (not is_friends or not is_submission);
create unique index albums_one_friends_per_creator on public.albums(creator_id) where is_friends;
alter table public.photos add column source_post_id uuid references public.guestbook_posts(id) on delete restrict;
create index photos_source_post on public.photos(source_post_id,id) where source_post_id is not null;
create index guestbook_pending_media on public.guestbook_posts(created_at,id) where has_media and media_ready and status='pending';
revoke select,insert,update,delete,truncate,references,trigger on public.albums,public.photos from anon,authenticated;
revoke insert(title,visibility), update(title,visibility) on public.albums from authenticated;
revoke update(status) on public.guestbook_posts from authenticated;

create or replace function bowen_private.friend_post_payload(pid uuid, actor uuid)
returns jsonb language sql stable security definer set search_path='' as $$
select jsonb_build_object('id',g.id,'body',g.body,'created_at',g.created_at,'nickname',u.nickname,
 'likes',(select count(*) from public.guestbook_likes l where l.post_id=g.id),
 'liked',exists(select 1 from public.guestbook_likes l where l.post_id=g.id and l.user_id=actor),
 'replies',(select count(*) from public.guestbook_posts r where r.parent_id=g.id and r.status='published'),
 'status',g.status,'photos',coalesce((select jsonb_agg(jsonb_build_object('id',f.id) order by f.uploaded_at,f.id)
 from public.photos f where f.source_post_id=g.id and f.ready),'[]'::jsonb))
from public.guestbook_posts g join public.profiles u on u.id=g.author_id where g.id=pid
$$;
revoke all on function bowen_private.friend_post_payload(uuid,uuid) from public,anon,authenticated;

create or replace function public.bowen_friend_media_op(op text, actor uuid, p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare staff boolean; pid uuid; aid uuid; rowinfo jsonb; count_photos int; count_ids int; bytes bigint; msg text;
 verdict text; visibility_value text; key_name text; cursor_time timestamptz; cursor_id uuid;
begin
 select coalesce((select role in ('admin','owner') from public.profiles where id=actor),false) into staff;
 if op='file' then
  select f.object_key into key_name from public.photos f join public.guestbook_posts g on g.id=f.source_post_id
  where f.id=(p->>'id')::uuid and f.ready and g.media_ready and
    (g.author_id=actor or staff or (g.status='published' and f.status='published'));
  return jsonb_build_object('key',key_name);
 end if;
 if op='media' then
  if jsonb_typeof(p->'ids') is distinct from 'array' or jsonb_array_length(p->'ids')>50 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('post_id',f.source_post_id,'id',f.id) order by f.uploaded_at,f.id)
    from public.photos f join public.guestbook_posts g on g.id=f.source_post_id
    where f.source_post_id in (select value::uuid from jsonb_array_elements_text(p->'ids'))
    and g.status='published' and g.media_ready and f.status='published' and f.ready),'[]'::jsonb);
 end if;
 if op='single' then
  select g.id into pid from public.guestbook_posts g where g.id=(p->>'id')::uuid
    and g.parent_id is null and g.status='published' and g.media_ready;
  if pid is null then return 'null'::jsonb; end if;
  return bowen_private.friend_post_payload(pid,actor);
 end if;
 if actor is null or not exists(select 1 from public.profiles q join auth.users u on u.id=q.id
   where q.id=actor and q.username is not null and u.email_confirmed_at is not null) then return '"login"'::jsonb; end if;
 if op='history' then
  cursor_time=(p->>'before')::timestamptz; cursor_id=(p->>'prior')::uuid;
  if (cursor_time is null)<>(cursor_id is null) then return '"invalid"'::jsonb; end if;
  return coalesce((select jsonb_agg(bowen_private.friend_post_payload(q.id,actor) order by q.created_at desc,q.id desc)
   from (select g.id,g.created_at from public.guestbook_posts g where g.author_id=actor and g.parent_id is null and g.media_ready
   and (cursor_time is null or (g.created_at,g.id)<(cursor_time,cursor_id)) order by g.created_at desc,g.id desc limit 20) q),'[]'::jsonb);
 end if;
 if op='review_list' then
  if not staff then return '"denied"'::jsonb; end if;
  return coalesce((select jsonb_agg(bowen_private.friend_post_payload(q.id,actor) order by (q.status='pending') desc,q.created_at desc,q.id desc)
   from (select g.id,g.status,g.created_at from public.guestbook_posts g where g.has_media and g.media_ready
   order by (g.status='pending') desc,g.created_at desc,g.id desc limit 50) q),'[]'::jsonb);
 end if;
 if op='album_edit' then
  aid=(p->>'id')::uuid;
  msg=btrim(p->>'title'); visibility_value=p->>'visibility';
  if (msg is null and visibility_value is null) or (msg is not null and char_length(msg) not between 1 and 80)
   or (visibility_value is not null and visibility_value not in ('private','public')) then return '"invalid"'::jsonb; end if;
  update public.albums a set title=coalesce(msg,a.title),visibility=coalesce(visibility_value,a.visibility)
   where a.id=aid and a.is_friends and (a.creator_id=actor or staff) and (visibility_value is null or a.creator_id=actor);
  if not found then return '"denied"'::jsonb; end if;
  return '"ok"'::jsonb;
 end if;
 pid=(p->>'id')::uuid;
 if pid is null then return '"invalid"'::jsonb; end if;
 if op='reserve' then
  msg=btrim(coalesce(p->>'body',''));
  if char_length(msg)>1000 or jsonb_typeof(p->'photos') is distinct from 'array'
   or jsonb_array_length(p->'photos') not between 1 and 3 then return '"invalid"'::jsonb; end if;
  select count(*)::int,count(distinct (a->>'id')::uuid)::int,coalesce(sum((a->>'size')::int+(a->>'thumb')::int),0)
   into count_photos,count_ids,bytes from jsonb_array_elements(p->'photos') as t(a)
   where (a->>'size')::int between 1 and 2200000 and (a->>'thumb')::int between 1 and 500000;
  if count_photos<>jsonb_array_length(p->'photos') or count_photos<>count_ids then return '"invalid"'::jsonb; end if;
  perform pg_advisory_xact_lock(17110730);
  if exists(select 1 from public.guestbook_posts g where g.id=pid)
    or exists(select 1 from public.photos f where f.id in (select (a->>'id')::uuid from jsonb_array_elements(p->'photos') t(a)))
    then return '"invalid"'::jsonb; end if;
  if (select count(*) from public.guestbook_posts g where g.author_id=actor and g.created_at>=now()-interval '1 minute')>=5
   or (select count(*) from public.photos f where f.uploader_id=actor and f.uploaded_at>=now()-interval '1 day')+count_photos>12
   or (select count(*) from public.photos)+count_photos>1900
   or (select coalesce(sum(f.size_bytes+f.thumb_bytes),0) from public.photos f)+bytes>780000000
   then return '"limited"'::jsonb; end if;
  perform pg_advisory_xact_lock(17110729);
  select a.id into aid from public.albums a where a.creator_id=actor and a.is_friends;
  if aid is null then
   if (select count(*) from public.albums)>=250 then return '"limited"'::jsonb; end if;
   insert into public.albums(creator_id,title,is_friends)
    values(actor,(select left(coalesce(nullif(btrim(u.nickname),''),u.username),75)||'的朋友圈' from public.profiles u where u.id=actor),true)
    returning id into aid;
  end if;
  insert into public.guestbook_posts(id,author_id,body,status,has_media,media_ready) values(pid,actor,msg,'pending',true,false);
  for rowinfo in select value from jsonb_array_elements(p->'photos') loop
   insert into public.photos(id,album_id,uploader_id,object_key,mime_type,size_bytes,thumb_bytes,title,source_post_id)
   values((rowinfo->>'id')::uuid,aid,actor,((rowinfo->>'id')::uuid)::text,'image/jpeg',(rowinfo->>'size')::int,(rowinfo->>'thumb')::int,'朋友圈照片',pid);
  end loop;
  return '"ok"'::jsonb;
 end if;
 if op in ('finish','cancel') then
  perform 1 from public.guestbook_posts g where g.id=pid and g.author_id=actor and g.has_media and not g.media_ready for update;
  if not found then return '"missing"'::jsonb; end if;
  if op='cancel' then
   delete from public.photos f where f.source_post_id=pid;
   delete from public.guestbook_posts g where g.id=pid;
   return '"ok"'::jsonb;
  end if;
  if not exists(select 1 from public.photos f where f.source_post_id=pid) or exists(
   select 1 from public.photos f where f.source_post_id=pid and (
    not exists(select 1 from storage.objects o where o.bucket_id='bowen-album' and o.name=f.object_key||'.jpg')
    or not exists(select 1 from storage.objects o where o.bucket_id='bowen-album' and o.name=f.object_key||'-thumb.jpg')
   )
  ) then return '"missing"'::jsonb; end if;
  verdict=case when staff then 'published' else 'pending' end;
  update public.photos f set ready=true,status=verdict where f.source_post_id=pid;
  update public.guestbook_posts g set status=verdict,media_ready=true where g.id=pid;
  return to_jsonb(verdict);
 end if;
 if op='review' then
  if not staff then return '"denied"'::jsonb; end if;
  verdict=p->>'status';
  if verdict is null or verdict not in ('published','hidden','rejected') then return '"invalid"'::jsonb; end if;
  update public.guestbook_posts g set status=verdict where g.id=pid and g.has_media and g.media_ready;
  if not found then return '"missing"'::jsonb; end if;
  update public.photos f set status=case when verdict='published' then 'published' else 'hidden' end where f.source_post_id=pid;
  return '"ok"'::jsonb;
 end if;
 return '"invalid"'::jsonb;
end$$;
revoke all on function public.bowen_friend_media_op(text,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.bowen_friend_media_op(text,uuid,jsonb) to service_role;

create or replace function public.bowen_album_op(op text, actor uuid, p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare staff boolean; member boolean; aid uuid; pid uuid; n text;
begin
 select coalesce((select role in ('admin','owner') from public.profiles where id=actor),false) into staff;
 select exists(select 1 from public.memberships where user_id=actor and revoked_at is null and active_from<=now() and expires_at>now()) into member;
 if op='list' then
  return jsonb_build_object('signedIn',actor is not null,'staff',staff,'canCreate',staff or member,
    'albums',coalesce((select jsonb_agg(to_jsonb(q)) from (select id,title,is_submission,visibility,is_friends,(is_friends and (creator_id=actor or staff)) is true as can_rename,(is_friends and creator_id=actor) is true as can_publish from public.albums where visibility='public' or creator_id=actor or staff order by is_submission desc,id asc limit 250)q),'[]'::jsonb),
    'photos',coalesce((select jsonb_agg(to_jsonb(q)) from (
      select f.id,f.album_id,f.title,f.caption,f.status,f.uploaded_at,f.source_post_id,
      case when staff or f.uploader_id=actor then u.nickname end as uploader,
      case when staff then u.username end as uploader_account
      from public.photos f join public.albums a on a.id=f.album_id left join public.profiles u on u.id=f.uploader_id
      where f.ready and (f.uploader_id=actor or staff or (f.status='published' and (a.visibility='public' or a.creator_id=actor) and (f.source_post_id is null or bowen_private.root_visible(f.source_post_id))))
      order by f.uploaded_at desc,f.id desc limit 2000
    )q),'[]'::jsonb));
 end if;
 if op='file' then
  select f.object_key into n from public.photos f join public.albums a on a.id=f.album_id
  where f.id=(p->>'id')::uuid and f.ready and (f.uploader_id=actor or staff or (f.status='published' and (a.visibility='public' or a.creator_id=actor) and (f.source_post_id is null or bowen_private.root_visible(f.source_post_id))));
  return jsonb_build_object('key',n);
 end if;
 if actor is null or not exists(select 1 from public.profiles where id=actor) then return '"login"'::jsonb; end if;
 if op='create' then
  if not (staff or member) then return '"denied"'::jsonb; end if;
  n=btrim(p->>'title');
  if n is null or char_length(n) not between 1 and 40 or n in ('英雄联盟','原神','其他','全部') or coalesce(p->>'visibility','') not in ('public','private') then return '"invalid"'::jsonb; end if;
  perform pg_advisory_xact_lock(17110729);
  if (select count(*) from public.albums)>=250 or (select count(*) from public.albums where creator_id=actor)>=20 then return '"limited"'::jsonb; end if;
  insert into public.albums(creator_id,title,visibility) values(actor,n,p->>'visibility');
  return '"ok"'::jsonb;
 end if;
 pid=(p->>'id')::uuid;
 if op='reserve' then
  aid=(p->>'album')::uuid;
  if not exists(select 1 from public.albums where id=aid and is_submission and id in ('00000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000003')) then return '"denied"'::jsonb; end if;
  perform pg_advisory_xact_lock(17110730);
  if (select count(*) from public.photos where uploader_id=actor and uploaded_at>now()-interval '1 day')>=12 or
     (select count(*) from public.photos)>=1900 or
     (select coalesce(sum(size_bytes+thumb_bytes),0) from public.photos)+(p->>'size')::int+(p->>'thumb')::int>780000000 then return '"limited"'::jsonb; end if;
  insert into public.photos(id,album_id,uploader_id,object_key,mime_type,size_bytes,thumb_bytes,title,caption)
  values(pid,aid,actor,pid::text,'image/jpeg',(p->>'size')::int,(p->>'thumb')::int,p->>'title',p->>'caption');
  return '"ok"'::jsonb;
 end if;
 if op in ('finish','cancel') then
  if op='finish' then update public.photos set ready=true,status=case when staff then 'published' else status end where id=pid and uploader_id=actor and source_post_id is null and not ready;
  else delete from public.photos where id=pid and uploader_id=actor and source_post_id is null and not ready;
  end if;
  if not found then return '"missing"'::jsonb; end if;
  return '"ok"'::jsonb;
 end if;
 if op='moderate' then
  if not staff then return '"denied"'::jsonb; end if;
  if coalesce(p->>'status','') not in ('published','hidden') then return '"invalid"'::jsonb; end if;
  aid=(p->>'album')::uuid;
  if aid is not null and not exists(select 1 from public.albums where id=aid and not is_friends) then return '"invalid"'::jsonb; end if;
  update public.photos set status=p->>'status',album_id=coalesce(aid,album_id) where id=pid and ready and source_post_id is null;
  if not found then return '"missing"'::jsonb; end if;
  return '"ok"'::jsonb;
 end if;
 return '"invalid"'::jsonb;
end$$;
revoke all on function public.bowen_album_op(text,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.bowen_album_op(text,uuid,jsonb) to service_role;
commit;
