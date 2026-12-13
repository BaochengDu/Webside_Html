begin;
set local lock_timeout='5s';
set local statement_timeout='45s';

-- One sanitized image per event. No public storage bucket or permanent URL.
create table bowen_private.travel_event_photos(
  event_id uuid primary key references bowen_private.travel_events(id) on delete cascade,
  id uuid unique not null default gen_random_uuid(),
  jpeg bytea not null check(octet_length(jpeg) between 8 and 409600)
);
alter table bowen_private.travel_event_photos enable row level security;
revoke all on bowen_private.travel_event_photos from public,anon,authenticated,service_role;

create function bowen_private.travel_photo_refs(result jsonb)
returns jsonb language sql stable set search_path='' as $$
 select case when result->>'status'='ok' and jsonb_typeof(result->'events')='array' then
   jsonb_set(result,'{events}',coalesce((
    select jsonb_agg(case when pic.id is null then item else item||jsonb_build_object('photo_id',pic.id) end order by ord)
      from jsonb_array_elements(result->'events') with ordinality a(item,ord)
      left join bowen_private.travel_event_photos pic on pic.event_id=(item->>'id')::uuid
   ),'[]'::jsonb)) else result end
$$;
revoke all on function bowen_private.travel_photo_refs(jsonb) from public,anon,authenticated,service_role;

create function public.bowen_travel_photo_detail(p jsonb)
returns jsonb language sql security definer set search_path='' as $$
 select bowen_private.travel_photo_refs(public.bowen_travel_op('get',p))
$$;

create function public.bowen_travel_photo_link_detail(p_token text)
returns jsonb language sql security definer set search_path='' as $$
 select bowen_private.travel_photo_refs(public.bowen_travel_link_read(p_token))
$$;

create function public.bowen_travel_photo_save(p jsonb,p_image text,p_remove boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb; bytes bytea; post_id uuid; scope_id uuid; used bigint;
begin
 if coalesce(p_remove,false)=(p_image is not null) then return '{"status":"invalid"}'; end if;
 if p_image is not null then
  if octet_length(p_image)>546136 or p_image !~ '^[A-Za-z0-9+/]+={0,2}$' then return '{"status":"invalid"}'; end if;
  bytes:=decode(p_image,'base64');
  if octet_length(bytes) not between 8 and 409600
   or substring(bytes from 1 for 3)<>decode('ffd8ff','hex')
   or substring(bytes from octet_length(bytes)-1 for 2)<>decode('ffd9','hex') then
    return '{"status":"invalid"}';
  end if;
 end if;
 -- This existing operation serializes writes by trip, checks editor rights
 -- and compare-and-swap revision, and returns the saved event ID.
 result:=public.bowen_travel_op('save',p);
 if result->>'status' is distinct from 'ok' then return result; end if;
 post_id:=(result->>'id')::uuid; scope_id:=(p->>'id')::uuid;
 if p_remove then
   delete from bowen_private.travel_event_photos f where f.event_id=post_id;
 else
   select coalesce(sum(octet_length(f.jpeg)),0) into used
   from bowen_private.travel_event_photos f join bowen_private.travel_events e on e.id=f.event_id
   where e.trip_id=scope_id and e.id<>post_id;
   -- Raising and handling rolls back the inner event change as well.
   if used+octet_length(bytes)>20971520 then
     raise exception using errcode='P4101', message='trip image budget';
   end if;
   insert into bowen_private.travel_event_photos(event_id,jpeg) values(post_id,bytes)
     on conflict(event_id) do update set id=excluded.id,jpeg=excluded.jpeg;
 end if;
 return result;
exception when sqlstate 'P4101' then return '{"status":"limited"}';
when invalid_parameter_value or invalid_text_representation then return '{"status":"invalid"}';
end;
$$;

create function public.bowen_travel_photo_read(p_trip uuid,p_event uuid,p_photo uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); bytes bytea;
begin
 if actor is null or not exists(select from auth.users u join public.profiles p on p.id=u.id
     where u.id=actor and u.email_confirmed_at is not null and p.username is not null) then return '{"status":"login"}'; end if;
 select f.jpeg into bytes from bowen_private.travel_event_photos f
 join bowen_private.travel_events e on e.id=f.event_id join bowen_private.travel_trips t on t.id=e.trip_id
 where f.id=p_photo and e.id=p_event and t.id=p_trip and (t.owner_id=actor
   or (exists(select from bowen_private.travel_members m where m.trip_id=t.id and m.user_id=actor)
       and not exists(select from bowen_private.dm_blocks b where
         (b.blocker,b.blocked) in ((actor,t.owner_id),(t.owner_id,actor)))));
 if bytes is null then return '{"status":"missing"}'; end if;
 return jsonb_build_object('status','ok','mime','image/jpeg','image_b64',replace(encode(bytes,'base64'),chr(10),''));
end;
$$;

create function public.bowen_travel_photo_link_read(p_token text,p_event uuid,p_photo uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare bytes bytea;
begin
 if coalesce(octet_length(p_token),0)<>32 or p_token !~ '^[A-Za-z0-9_-]{32}$' then return '{"status":"missing"}'; end if;
 select f.jpeg into bytes from bowen_private.travel_public_links l
 join bowen_private.travel_events e on e.trip_id=l.trip_id join bowen_private.travel_event_photos f on f.event_id=e.id
 where l.token_hash=sha256(convert_to(p_token,'UTF8')) and l.expires_at>clock_timestamp() and e.id=p_event and f.id=p_photo;
 if bytes is null then return '{"status":"missing"}'; end if;
 return jsonb_build_object('status','ok','mime','image/jpeg','image_b64',replace(encode(bytes,'base64'),chr(10),''));
end;
$$;

revoke all on function public.bowen_travel_photo_detail(jsonb),public.bowen_travel_photo_link_detail(text),
 public.bowen_travel_photo_save(jsonb,text,boolean),public.bowen_travel_photo_read(uuid,uuid,uuid),
 public.bowen_travel_photo_link_read(text,uuid,uuid) from public,anon,authenticated,service_role;
grant execute on function public.bowen_travel_photo_detail(jsonb),public.bowen_travel_photo_save(jsonb,text,boolean),
 public.bowen_travel_photo_read(uuid,uuid,uuid) to authenticated;
grant execute on function public.bowen_travel_photo_link_detail(text),public.bowen_travel_photo_link_read(text,uuid,uuid) to anon;
commit;
