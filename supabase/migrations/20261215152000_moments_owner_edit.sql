begin;

create table if not exists bowen_private.moment_owner_edits (
 request_id uuid primary key,
 actor_id uuid not null,
 post_id uuid not null,
 before_body text not null,
 after_body text not null,
 before_photo_ids uuid[] not null,
 after_photo_ids uuid[] not null,
 removed_keys text[] not null,
 created_at timestamptz not null default now()
);
revoke all on bowen_private.moment_owner_edits from public,anon,authenticated,service_role;

create or replace function public.bowen_moments_owner_edit(op text, actor uuid, p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 g public.guestbook_posts%rowtype; pid uuid; rid uuid; aid uuid; msg text; revision text;
 old_ids uuid[]; kept uuid[]; added uuid[]; removed text[]; added_bytes bigint;
 rowinfo jsonb; prior bowen_private.moment_owner_edits%rowtype;
begin
 if actor is null or not exists (
   select 1 from auth.users u join public.profiles x on x.id=u.id
   where x.id=actor and u.email_confirmed_at is not null and x.username is not null
 ) then return '{"status":"login"}'; end if;
 perform 1 from public.profiles x where x.id=actor and x.role='owner' for share;
 if not found then return '{"status":"denied"}'; end if;
 if op='access' then return '{"status":"ok"}'; end if;
 if op not in ('read','apply','receipt') then return '{"status":"invalid"}'; end if;
 pid := (p->>'id')::uuid;
 if pid is null then return '{"status":"invalid"}'; end if;
 if op in ('apply','receipt') then
  rid := (p->>'request_id')::uuid;
  if rid is null then return '{"status":"invalid"}'; end if;
  if op='apply' then perform pg_advisory_xact_lock(hashtextextended('moment-edit:'||rid::text,0)); end if;
  select * into prior from bowen_private.moment_owner_edits e where e.request_id=rid;
  if found then
   if prior.actor_id<>actor or prior.post_id<>pid then return '{"status":"invalid"}'; end if;
   return jsonb_build_object('status','ok','replayed',true,'removed',prior.removed_keys);
  end if;
  if op='receipt' then return '{"status":"missing"}'; end if;
 end if;
 if op='apply' then
  perform pg_advisory_xact_lock(17110730);
  select * into g from public.guestbook_posts q where q.id=pid and q.parent_id is null and q.status='published' and q.media_ready for update;
 else
  select * into g from public.guestbook_posts q where q.id=pid and q.parent_id is null and q.status='published' and q.media_ready;
 end if;
 if not found then return '{"status":"missing"}'; end if;
 select coalesce(array_agg(f.id order by f.uploaded_at,f.id),'{}'::uuid[]) into old_ids
   from public.photos f where f.source_post_id=pid and f.ready and f.status='published';
 revision := md5(jsonb_build_array(g.body,old_ids)::text);
 if op='read' then return jsonb_build_object('status','ok','body',g.body,'photos',old_ids,'version',revision); end if;
 if revision is distinct from p->>'version' then return '{"status":"conflict"}'; end if;
 msg := btrim(p->>'body');
 if msg is null or char_length(msg)>1000 or jsonb_typeof(p->'keep') is distinct from 'array'
   or jsonb_typeof(p->'add') is distinct from 'array' then return '{"status":"invalid"}'; end if;
 if jsonb_array_length(p->'keep')+jsonb_array_length(p->'add')>3
   or (msg='' and jsonb_array_length(p->'keep')+jsonb_array_length(p->'add')=0) then return '{"status":"invalid"}'; end if;
 select coalesce(array_agg(value::uuid),'{}'::uuid[]) into kept from jsonb_array_elements_text(p->'keep');
 select coalesce(array_agg((value->>'id')::uuid),'{}'::uuid[]),coalesce(sum((value->>'size')::bigint+(value->>'thumb')::bigint),0)
 into added,added_bytes from jsonb_array_elements(p->'add');
 if not kept<@old_ids or cardinality(kept)<>(select count(distinct v) from unnest(kept) v)
   or cardinality(added)<>(select count(distinct v) from unnest(added) v) then return '{"status":"invalid"}'; end if;
 if cardinality(added)>0 then
  if exists(select 1 from jsonb_array_elements(p->'add') a
   where not coalesce((a->>'size')::int between 1 and 999999 and (a->>'thumb')::int between 1 and 350000,false)
    or not exists(select 1 from storage.objects o where o.bucket_id='bowen-album' and o.name=(a->>'id')||'.jpg')
    or not exists(select 1 from storage.objects o where o.bucket_id='bowen-album' and o.name=(a->>'id')||'-thumb.jpg'))
   or exists(select 1 from public.photos f where f.id=any(added)) then return '{"status":"invalid"}'; end if;
  if (select count(*) from public.photos)+cardinality(added)-(cardinality(old_ids)-cardinality(kept))>1900
   or (select coalesce(sum(size_bytes+thumb_bytes),0) from public.photos)
     -(select coalesce(sum(size_bytes+thumb_bytes),0) from public.photos where id=any(old_ids) and not id=any(kept))
     +added_bytes>780000000 then return '{"status":"limited"}'; end if;
  perform pg_advisory_xact_lock(17110729);
  select a.id into aid from public.albums a where a.creator_id=g.author_id and a.is_friends;
  if aid is null then
   if (select count(*) from public.albums)>=250 then return '{"status":"limited"}'; end if;
   insert into public.albums(creator_id,title,is_friends)
    values(g.author_id,(select left(coalesce(nullif(btrim(u.nickname),''),u.username),75)||'的朋友圈' from public.profiles u where u.id=g.author_id),true)
    returning id into aid;
  end if;
 end if;
 with deleted as (
  delete from public.photos f where f.source_post_id=pid and f.id=any(old_ids) and not f.id=any(kept) returning f.object_key
 )
 select coalesce(array_agg(object_key),'{}'::text[]) into removed from deleted;
 for rowinfo in select value from jsonb_array_elements(p->'add') loop
  insert into public.photos(id,album_id,uploader_id,object_key,mime_type,size_bytes,thumb_bytes,title,source_post_id,ready,status)
   values((rowinfo->>'id')::uuid,aid,actor,((rowinfo->>'id')::uuid)::text,'image/jpeg',(rowinfo->>'size')::int,
    (rowinfo->>'thumb')::int,'朋友圈照片',pid,true,'published');
 end loop;
 update public.guestbook_posts set body=msg,has_media=cardinality(kept)+cardinality(added)>0 where id=pid;
 insert into bowen_private.moment_owner_edits(request_id,actor_id,post_id,before_body,after_body,before_photo_ids,after_photo_ids,removed_keys)
  values(rid,actor,pid,g.body,msg,old_ids,kept||added,removed);
 return jsonb_build_object('status','ok','replayed',false,'removed',removed);
end$$;
revoke all on function public.bowen_moments_owner_edit(text,uuid,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_moments_owner_edit(text,uuid,jsonb) to service_role;

commit;
