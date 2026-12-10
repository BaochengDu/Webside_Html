begin;
-- Reuse the public feed's visibility rules. Only the author can see their own
-- pending/hidden/rejected history, and media not yet committed never appears.
create index if not exists guestbook_personal_moments_page
 on public.guestbook_posts(author_id,created_at desc,id desc)
 where parent_id is null and media_ready;
create function public.bowen_personal_moments(actor uuid,p jsonb)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare peer uuid; input_handle text; page_size int; cursor_time timestamptz; cursor_id uuid;
 payload jsonb; more boolean;
begin
 if actor is null or not exists(select 1 from public.profiles u join auth.users a on a.id=u.id
       where u.id=actor and u.username is not null and a.email_confirmed_at is not null)
 then return jsonb_build_object('status','login'); end if;
 if jsonb_typeof(p) is distinct from 'object' then return jsonb_build_object('status','invalid'); end if;
 input_handle=p->>'user';
 if input_handle is null or input_handle !~ '^[a-z0-9_]{3,32}$' or coalesce(p->>'limit','') not in ('1','12')
  or (p->>'before' is null)<>(p->>'prior' is null) then return jsonb_build_object('status','invalid'); end if;
 begin
  page_size=(p->>'limit')::integer;
  cursor_time=(p->>'before')::timestamptz;
  cursor_id=(p->>'prior')::uuid;
 exception when data_exception then return jsonb_build_object('status','invalid'); end;
 select u.id into peer from public.profiles u where u.username=input_handle;
 if peer is null then return jsonb_build_object('status','missing'); end if;
 with candidates as (
  select g.id,g.created_at from public.guestbook_posts g
  where g.author_id=peer and g.parent_id is null and g.media_ready
    and (peer=actor or g.status='published')
    and (cursor_time is null or (g.created_at,g.id)<(cursor_time,cursor_id))
  order by g.created_at desc,g.id desc limit page_size+1
 ), selected as (
  select c.id,c.created_at from candidates c order by c.created_at desc,c.id desc limit page_size
 ), rows as (
  select s.id,s.created_at,
  case when peer=actor then bowen_private.friend_post_payload(s.id,actor)
  else jsonb_set(bowen_private.friend_post_payload(s.id,actor),'{photos}',coalesce((
    select jsonb_agg(jsonb_build_object('id',f.id) order by f.uploaded_at,f.id)
    from public.photos f where f.source_post_id=s.id and f.ready and f.status='published'
   ),'[]'::jsonb)) end item
  from selected s
 )
 select coalesce((select jsonb_agg(r.item order by r.created_at desc,r.id desc) from rows r),'[]'::jsonb),
        (select count(*)>page_size from candidates) into payload,more;
 return jsonb_build_object('status','ok','items',payload,'has_more',more);
end$$;
revoke all on function public.bowen_personal_moments(uuid,jsonb) from public,anon,authenticated;
grant execute on function public.bowen_personal_moments(uuid,jsonb) to service_role;
commit;
