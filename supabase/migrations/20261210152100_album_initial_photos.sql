begin;
create temporary table album_import(id uuid,album_id uuid,title text,caption text,bytes integer,thumb integer) on commit drop;
insert into album_import values ('c2fb10fe-e4af-59bf-92d7-460f05d74b7d','00000000-0000-4000-8000-000000000002','明霄灯海','甘雨 刻晴',343870,31917),
('c0c883e5-c94f-5d0b-8f64-86b40038b13b','00000000-0000-4000-8000-000000000003','塞尔达','塞尔达是天',376705,36677),
('7685ad20-82e8-5881-9a41-0d4697b424da','00000000-0000-4000-8000-000000000001','英雄联盟','凤凰传奇',426173,34630),
('a4b53b16-5e73-5e16-838a-e7581e7e4234','00000000-0000-4000-8000-000000000001','KDA','POP/Star',472757,44728),
('56695af7-2cfa-51d2-a0c2-2ef135bf0c63','00000000-0000-4000-8000-000000000003','这是啥啊','我忘了',456558,41841),
('4c576c1b-ce8b-5b5a-8b99-881f0e89d16a','00000000-0000-4000-8000-000000000003','小姐姐','全是白丝',368142,46601),
('0fe3404e-b0ae-5593-abc2-4c8a0bba665d','00000000-0000-4000-8000-000000000003','自然风光','壮丽的自然山水景观',254361,19674),
('a3930ebb-657d-5095-9064-e36c9ae3b63d','00000000-0000-4000-8000-000000000002','诺艾尔','女仆大战4小宝',232050,22554),
('6a477e2c-6b8b-5edc-9ed1-2f15b5dcb700','00000000-0000-4000-8000-000000000002','蒙德','风起蒙德',482523,46432),
('63188f50-39bd-5b03-be2f-ba1cc571c9aa','00000000-0000-4000-8000-000000000002','菲谢尔','现身吧！奥兹！',351950,39091),
('89b4d07a-d3a2-5e98-a7ca-00ecf34ace19','00000000-0000-4000-8000-000000000002','七七','想喝椰奶了',360708,40845);
do $$
begin
 if (select count(*) from public.profiles where role='owner')<>1 then raise exception 'Owner not unique'; end if;
 if exists (select 1 from pg_temp.album_import f where not exists(select 1 from storage.objects o where o.bucket_id='bowen-album' and o.name=f.id::text||'.jpg') or not exists(select 1 from storage.objects o where o.bucket_id='bowen-album' and o.name=f.id::text||'-thumb.jpg')) then raise exception 'Source images missing'; end if;
end$$;
insert into public.photos(id,album_id,uploader_id,object_key,mime_type,size_bytes,thumb_bytes,title,caption,status,ready)
select p.id,p.album_id,u.id,p.id::text,'image/jpeg',p.bytes,p.thumb,p.title,p.caption,'published',true
from pg_temp.album_import p join public.profiles u on u.role='owner'
on conflict(id) do nothing;
commit;
select a.title,count(*) from public.photos f join public.albums a on a.id=f.album_id where a.is_submission and f.ready and f.status='published' group by a.title order by a.title;
