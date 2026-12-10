begin;
drop index if exists public.albums_single_submission;
insert into public.albums(id,creator_id,title,visibility,is_submission)
values
 ('00000000-0000-4000-8000-000000000001',null,'英雄联盟','public',true),
 ('00000000-0000-4000-8000-000000000002',null,'原神','public',true),
 ('00000000-0000-4000-8000-000000000003',null,'其他','public',true)
on conflict(id) do update set title=excluded.title, visibility='public', is_submission=true;
alter table public.photos add column if not exists title text not null default '' check(char_length(title)<=80);
alter table public.photos add column if not exists ready boolean not null default false;
alter table public.photos add column if not exists thumb_bytes integer not null default 0 check(thumb_bytes between 0 and 500000);
create index if not exists photos_recent_uploader on public.photos(uploader_id,uploaded_at desc);
revoke all on public.albums, public.photos from anon,authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('bowen-album','bowen-album',false,2200000,array['image/jpeg'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;

create or replace function public.bowen_album_op(op text, actor uuid, p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare staff boolean; member boolean; aid uuid; pid uuid; n text;
begin
 select coalesce((select role in ('admin','owner') from public.profiles where id=actor),false) into staff;
 select exists(select 1 from public.memberships where user_id=actor and revoked_at is null and active_from<=now() and expires_at>now()) into member;
 if op='list' then
  return jsonb_build_object('signedIn',actor is not null,'staff',staff,'canCreate',staff or member,
    'albums',coalesce((select jsonb_agg(to_jsonb(q)) from (select id,title,is_submission,visibility from public.albums where visibility='public' or creator_id=actor or staff order by is_submission desc,id asc limit 250)q),'[]'::jsonb),
    'photos',coalesce((select jsonb_agg(to_jsonb(q)) from (
      select f.id,f.album_id,f.title,f.caption,f.status,f.uploaded_at,
      case when staff or f.uploader_id=actor then u.nickname end as uploader,
      case when staff then u.username end as uploader_account
      from public.photos f join public.albums a on a.id=f.album_id left join public.profiles u on u.id=f.uploader_id
      where f.ready and (f.uploader_id=actor or staff or (f.status='published' and (a.visibility='public' or a.creator_id=actor)))
      order by f.uploaded_at desc,f.id desc limit 2000
    )q),'[]'::jsonb));
 end if;
 if op='file' then
  select f.object_key into n from public.photos f join public.albums a on a.id=f.album_id
  where f.id=(p->>'id')::uuid and f.ready and (f.uploader_id=actor or staff or (f.status='published' and (a.visibility='public' or a.creator_id=actor)));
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
  if op='finish' then update public.photos set ready=true where id=pid and uploader_id=actor and not ready;
  else delete from public.photos where id=pid and uploader_id=actor and not ready;
  end if;
  if not found then return '"missing"'::jsonb; end if;
  return '"ok"'::jsonb;
 end if;
 if op='moderate' then
  if not staff then return '"denied"'::jsonb; end if;
  if coalesce(p->>'status','') not in ('published','hidden') then return '"invalid"'::jsonb; end if;
  aid=(p->>'album')::uuid;
  update public.photos set status=p->>'status',album_id=coalesce(aid,album_id) where id=pid and ready;
  if not found then return '"missing"'::jsonb; end if;
  return '"ok"'::jsonb;
 end if;
 return '"invalid"'::jsonb;
end$$;
revoke all on function public.bowen_album_op(text,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.bowen_album_op(text,uuid,jsonb) to service_role;
commit;
