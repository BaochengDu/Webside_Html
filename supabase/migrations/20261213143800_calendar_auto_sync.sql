begin;
set local lock_timeout='5s';

create or replace function bowen_private.calendar_data_valid(d jsonb)
returns boolean language plpgsql immutable set search_path='' as $$
declare k text; item jsonb; key_count int; id_list text[]; ident text; t text; day text;
begin
 if jsonb_typeof(d) is distinct from 'object' or octet_length(d::text)>450000 then return false; end if;
 select count(*) into key_count from jsonb_object_keys(d);
 if key_count<>2 or jsonb_typeof(d->'notes') is distinct from 'array' or jsonb_typeof(d->'templates') is distinct from 'array' then return false; end if;
 if jsonb_array_length(d->'notes')>2200 or jsonb_array_length(d->'templates')>60 then return false; end if;
 foreach k in array array['notes','templates'] loop
   id_list:='{}'::text[];
   for item in select value from jsonb_array_elements(d->k) loop
     if jsonb_typeof(item) is distinct from 'object' then return false; end if;
     select count(*) into key_count from jsonb_object_keys(item);
     if key_count<>(case when k='notes' then 6 else 5 end)+(case when item ? 'color' then 1 else 0 end) then return false; end if;
     if item ? 'color' and (jsonb_typeof(item->'color') is distinct from 'string'
       or item->>'color' not in ('','purple','blue','green','amber','pink','gray')) then return false; end if;
     if jsonb_typeof(item->'id') is distinct from 'string' or jsonb_typeof(item->'title') is distinct from 'string'
       or jsonb_typeof(item->'body') is distinct from 'string' or jsonb_typeof(item->'time') is distinct from 'string'
       or jsonb_typeof(item->'remind') is distinct from 'boolean' then return false;
     end if;
     ident:=item->>'id'; t:=item->>'time';
     if ident !~ '^[A-Za-z0-9_-]{1,80}$' or ident=any(id_list) or char_length(btrim(item->>'title')) not between 1 and 80
        or char_length(item->>'body')>1200 or (t<>'' and t!~'^(0[0-9]|1[0-9]|2[0-3]):[0-5][0-9]$')
        or ((item->>'remind')::boolean and t='') then return false; end if;
     id_list:=array_append(id_list,ident);
     if k='notes' then
       day:=item->>'date';
       if jsonb_typeof(item->'date') is distinct from 'string' or day !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
         or day::date not between date '1900-01-01' and date '2199-12-31' then return false; end if;
     end if;
   end loop;
 end loop;
 return true;
exception when invalid_datetime_format or datetime_field_overflow or invalid_text_representation then return false;
end $$;
revoke all on function bowen_private.calendar_data_valid(jsonb) from public,anon,authenticated,service_role;

create table bowen_private.calendar_deleted(
 user_id uuid not null references public.profiles(id) on delete cascade,
 bucket text not null check(bucket in ('notes','templates')),
 record_id text not null check(record_id ~ '^[A-Za-z0-9_-]{1,80}$'),
 primary key(user_id,bucket,record_id)
);
alter table bowen_private.calendar_deleted enable row level security;
revoke all on bowen_private.calendar_deleted from public,anon,authenticated,service_role;

create function bowen_private.calendar_filter_resurrections()
returns trigger language plpgsql security definer set search_path='' as $$
declare prev jsonb;
begin
 if tg_op='UPDATE' then prev:=old.data;else prev:='{}'::jsonb;end if;
 select jsonb_object_agg(k.bucket,coalesce((
   select jsonb_agg(case when r.doc ? 'color' or older.doc->'color' is null
                  then r.doc else r.doc||jsonb_build_object('color',older.doc->'color') end order by r.ord)
   from jsonb_array_elements(new.data->k.bucket) with ordinality r(doc,ord)
   left join lateral (select x.doc from jsonb_array_elements(prev->k.bucket) x(doc)
                       where x.doc->>'id'=r.doc->>'id') older on true
   where not exists(select from bowen_private.calendar_deleted d where d.user_id=new.user_id and d.bucket=k.bucket and d.record_id=r.doc->>'id')
 ),'[]'::jsonb)) into new.data from unnest(array['notes','templates']) k(bucket);
 return new;
end $$;
revoke all on function bowen_private.calendar_filter_resurrections() from public,anon,authenticated,service_role;
create trigger calendar_filter_resurrections before insert or update of data on bowen_private.calendar_cloud
for each row execute function bowen_private.calendar_filter_resurrections();

create function bowen_private.calendar_sync_id_lists(p jsonb) returns boolean
language plpgsql immutable set search_path='' as $$
declare bucket text;
begin
 if jsonb_typeof(p) is distinct from 'object' or (select count(*) from jsonb_object_keys(p))<>2 then return false;end if;
 foreach bucket in array array['notes','templates'] loop
  if jsonb_typeof(p->bucket) is distinct from 'array' then return false;end if;
  if jsonb_array_length(p->bucket)>(case when bucket='notes' then 2200 else 60 end) then return false;end if;
  if exists(select from jsonb_array_elements(p->bucket) item
   where jsonb_typeof(item) is distinct from 'string' or (item #>> '{}') !~ '^[A-Za-z0-9_-]{1,80}$') then return false;end if;
 end loop;
 return true;
end $$;
revoke all on function bowen_private.calendar_sync_id_lists(jsonb) from public,anon,authenticated,service_role;

create function public.bowen_calendar_auto(p_actor uuid,op text,p jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare st bowen_private.calendar_cloud;gone jsonb;
begin
 if p_actor is null or not exists (select from auth.users u join public.profiles pr on pr.id=u.id
   where u.id=p_actor and u.email_confirmed_at is not null and pr.username is not null)
 then return '{"status":"login"}';end if;
 if not exists(select from bowen_private.calendar_cloud_config c where c.enabled) then return '{"status":"disabled"}';end if;
 if jsonb_typeof(p) is distinct from 'object' then return '{"status":"invalid"}';end if;
 if op='sync_pull' then
  if (select count(*) from jsonb_object_keys(p))<>1 or not bowen_private.calendar_sync_id_lists(p->'ids') then return '{"status":"invalid"}';end if;
  select * into st from bowen_private.calendar_cloud c where c.user_id=p_actor for share;
  if not found or st.expires_at<=clock_timestamp() then return '{"status":"inactive"}';end if;
  select jsonb_object_agg(k.bucket,coalesce((
   select jsonb_agg(d.record_id order by d.record_id) from bowen_private.calendar_deleted d
   where d.user_id=p_actor and d.bucket=k.bucket and (p->'ids'->k.bucket) ? d.record_id
  ),'[]'::jsonb)) into gone from unnest(array['notes','templates']) k(bucket);
  return jsonb_build_object('status','ok','active',true,'rev',st.rev,'data',st.data,'deleted',gone);
 elsif op='sync_push' then
  if (select count(*) from jsonb_object_keys(p))<>3 or not bowen_private.calendar_sync_id_lists(p->'deleted')
   or jsonb_typeof(p->'rev') is distinct from 'number' or (p->>'rev') !~ '^[0-9]{1,10}$'
   or not bowen_private.calendar_data_valid(p->'data') then return '{"status":"invalid"}';end if;
  select * into st from bowen_private.calendar_cloud c where c.user_id=p_actor for update;
  if not found or st.expires_at<=clock_timestamp() then return '{"status":"inactive"}';end if;
  if st.rev<>(p->>'rev')::int then return jsonb_build_object('status','conflict','rev',st.rev);end if;
  insert into bowen_private.calendar_deleted(user_id,bucket,record_id)
  select p_actor,k.bucket,ids.entry from unnest(array['notes','templates']) k(bucket)
  cross join lateral jsonb_array_elements_text(p->'deleted'->k.bucket) ids(entry)
  union
  select p_actor,k.bucket,older.doc->>'id' from unnest(array['notes','templates']) k(bucket)
  cross join lateral jsonb_array_elements(st.data->k.bucket) older(doc)
  where not exists(select from jsonb_array_elements(p->'data'->k.bucket) newer(doc) where newer.doc->>'id'=older.doc->>'id')
  on conflict do nothing;
  update bowen_private.calendar_cloud c set rev=c.rev+1,data=p->'data' where c.user_id=p_actor returning * into st;
  return jsonb_build_object('status','ok','active',true,'rev',st.rev,'data',st.data);
 end if;
 return '{"status":"invalid"}';
exception when numeric_value_out_of_range then return '{"status":"invalid"}';
end $$;
revoke all on function public.bowen_calendar_auto(uuid,text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_calendar_auto(uuid,text,jsonb) to service_role;
commit;
