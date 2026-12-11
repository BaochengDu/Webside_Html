begin;

create or replace function public.bowen_my_follow_list(p_direction text, p_after text default null)
returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=auth.uid(); result jsonb; n bigint;
begin
 if actor is null or not exists (
   select 1 from auth.users u join public.profiles a on a.id=u.id
    where a.id=actor and a.username is not null and u.email_confirmed_at is not null
 ) then return jsonb_build_object('status','login'); end if;
 if p_direction is null or p_direction not in ('followers','following')
    or (p_after is not null and p_after !~ '^[a-z0-9_]{3,32}$')
 then return jsonb_build_object('status','invalid'); end if;

 select coalesce(jsonb_agg(to_jsonb(row_item) order by row_item.username collate "C"),'[]'::jsonb), count(*)
   into result,n
 from (
  select a.username,a.nickname
  from (
    select f.follower as peer from bowen_private.profile_follows f
      where p_direction='followers' and f.followed=actor
    union all
    select f.followed as peer from bowen_private.profile_follows f
      where p_direction='following' and f.follower=actor
  ) related
  join public.profiles a on a.id=related.peer and a.username is not null
  join auth.users u on u.id=a.id and u.email_confirmed_at is not null
  where (p_after is null or a.username collate "C">p_after collate "C")
    and not exists (
      select 1 from bowen_private.dm_blocks b
      where (b.blocker,b.blocked) in ((actor,related.peer),(related.peer,actor))
    )
  order by a.username collate "C" limit 31
 ) row_item;
 return jsonb_build_object('status','ok','items',result-30,'has_more',n>30);
end
$$;

revoke all on function public.bowen_my_follow_list(text,text) from public,anon,authenticated,service_role;
grant execute on function public.bowen_my_follow_list(text,text) to authenticated;
commit;
