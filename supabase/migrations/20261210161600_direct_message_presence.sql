begin;
-- One ephemeral signal per account, updated only by a foreground DM heartbeat.
-- The actual timestamp is never exposed to a site client.
create table bowen_private.dm_presence (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 seen_at timestamptz not null
);
alter table bowen_private.dm_presence enable row level security;
revoke all on bowen_private.dm_presence from public,anon,authenticated,service_role;

create or replace function public.bowen_direct_message_presence()
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); seen timestamptz:=clock_timestamp();
begin
 if actor is null or not exists(select 1 from auth.users u join public.profiles a on a.id=u.id
  where u.id=actor and u.email_confirmed_at is not null and a.username is not null)
 then return jsonb_build_object('status','login'); end if;
 -- The WHERE on conflict enforces the interval for concurrent heartbeats, too.
 if not exists(select 1 from bowen_private.dm_presence r where r.user_id=actor and r.seen_at>seen-interval '25 seconds') then
  insert into bowen_private.dm_presence as r(user_id,seen_at) values(actor,seen)
   on conflict(user_id) do update set seen_at=excluded.seen_at
   where r.seen_at<=excluded.seen_at-interval '25 seconds';
 end if;
 return jsonb_build_object('status','ok');
end$$;
revoke all on function public.bowen_direct_message_presence() from public,anon,authenticated,service_role;
grant execute on function public.bowen_direct_message_presence() to authenticated;

create or replace function bowen_private.dm_thread_view(t bowen_private.dm_threads, actor uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'id',t.id,'username',p.username,'nickname',p.nickname,'status',t.status,
  'direction',case when t.requester=actor then 'outgoing' else 'incoming' end,
  'updated_at',t.updated_at,
  'blocked_by_me',exists(select 1 from bowen_private.dm_blocks b where b.blocker=actor and b.blocked=p.id),
  'can_send',t.status='accepted' and not v.blocked,
  'online',t.status='accepted' and not v.blocked and exists(select 1 from bowen_private.dm_presence r
     where r.user_id=p.id and r.seen_at>statement_timestamp()-interval '90 seconds'),
  'unread', (case when t.status='pending' and t.requester<>actor and not t.request_read then 1 else 0 end)
    +(select count(*) from bowen_private.dm_messages m where m.thread_id=t.id and m.sender_id<>actor
     and m.seq>case when actor=t.first_user then t.first_read_seq else t.second_read_seq end)
 )
 from public.profiles p
 cross join lateral (select exists(select 1 from bowen_private.dm_blocks b where
    (b.blocker,b.blocked) in ((actor,p.id),(p.id,actor))) as blocked) v
 where p.id=case when actor=t.first_user then t.second_user when actor=t.second_user then t.first_user end
$$;
revoke all on function bowen_private.dm_thread_view(bowen_private.dm_threads,uuid) from public,anon,authenticated,service_role;
commit;
