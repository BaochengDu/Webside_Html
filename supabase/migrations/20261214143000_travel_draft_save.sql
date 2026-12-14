begin;
set local lock_timeout='5s';
set local statement_timeout='45s';
create table bowen_private.travel_draft_saves(
 user_id uuid not null references public.profiles(id) on delete cascade,
 request_id uuid not null,
 trip_id uuid references bowen_private.travel_trips(id) on delete set null,
 created_at timestamptz not null default now(),
 primary key(user_id,request_id)
);
alter table bowen_private.travel_draft_saves enable row level security;
revoke all on bowen_private.travel_draft_saves from public,anon,authenticated,service_role;

create function public.bowen_travel_save_draft(p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 actor uuid:=auth.uid(); draft_request uuid; existing bowen_private.travel_draft_saves;
 result jsonb; err text; tid uuid; item jsonb;
begin
 if actor is null or not exists(select from auth.users u join public.profiles pr on pr.id=u.id
   where u.id=actor and u.email_confirmed_at is not null and pr.username is not null)
 then return '{"status":"login"}'; end if;
 if jsonb_typeof(p) is distinct from 'object' or pg_column_size(p)>50000
  or not p ?& array['job','title','start','end','events']
  or (p-array['job','title','start','end','events'])<>'{}'::jsonb
  or coalesce(p->>'job','') !~ '^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$'
  or jsonb_typeof(p->'events') is distinct from 'array'
 then return '{"status":"invalid"}'; end if;
 if jsonb_array_length(p->'events') not between 1 and 84 then return '{"status":"invalid"}'; end if;
 draft_request=(p->>'job')::uuid;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,771210));
 select s.* into existing from bowen_private.travel_draft_saves s
 where s.user_id=actor and s.request_id=draft_request;
 if found then
  if existing.trip_id is null then return '{"status":"missing"}'; end if;
  return jsonb_build_object('status','ok','id',existing.trip_id,'replayed',true);
 end if;
 result:=public.bowen_travel_op('create',p-array['job','events']);
 if result->>'status' is distinct from 'ok' then return result; end if;
 tid=(result->>'id')::uuid;
 for item in select value from jsonb_array_elements(p->'events') loop
  if jsonb_typeof(item) is distinct from 'object'
   or not item ?& array['day','at','place','note','map']
   or (item-array['day','at','place','note','map'])<>'{}'::jsonb
   or exists(select from jsonb_each(item) v where jsonb_typeof(v.value)<>'string')
  then raise exception using errcode='PDT01',message='invalid'; end if;
  result:=public.bowen_travel_op('save',item||jsonb_build_object('id',tid));
  if result->>'status' is distinct from 'ok'
  then raise exception using errcode='PDT01',message=coalesce(result->>'status','invalid'); end if;
 end loop;
 insert into bowen_private.travel_draft_saves values(actor,draft_request,tid,clock_timestamp());
 return jsonb_build_object('status','ok','id',tid,'replayed',false);
exception when sqlstate 'PDT01' then
 get stacked diagnostics err=message_text;
 return jsonb_build_object('status',case when err in ('denied','limited','invalid') then err else 'invalid' end);
end $$;
revoke all on function public.bowen_travel_save_draft(jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_travel_save_draft(jsonb) to authenticated;
commit;
