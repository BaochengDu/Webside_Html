begin;
set local lock_timeout = '5s';
set local statement_timeout = '45s';
-- Additive; does not replace legacy functions, alter retention, or create realtime publications.
-- Quoted text is read from the original message inside its own conversation; it is not snapshotted.

alter table bowen_private.dm_messages
 add column if not exists reply_to_id uuid,
 add column if not exists edited_at timestamptz,
 add column if not exists recalled_at timestamptz;
create index if not exists dm_chat_changes on bowen_private.dm_messages (thread_id, (greatest(edited_at,recalled_at)) desc)
 where edited_at is not null or recalled_at is not null;
create index if not exists dm_chat_changes_reply on bowen_private.dm_messages (thread_id, reply_to_id) where reply_to_id is not null;

create or replace function bowen_private.direct_message_actions_row(m bowen_private.dm_messages, actor uuid)
returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object(
  'id',m.id,'body',case when m.recalled_at is not null then '消息已撤回' else m.body end,
  'mine',m.sender_id=actor,'created_at',m.created_at,'reply_to_id',m.reply_to_id,
  'edited_at',m.edited_at,'recalled_at',m.recalled_at,'reply_preview',
  case when m.recalled_at is not null or m.reply_to_id is null then null else coalesce(
   (select case when q.recalled_at is not null then '消息已撤回'
               when left(q.body,2)='[[' then '[附件]'
               else left(regexp_replace(q.body,'[[:space:]]+',' ','g'),120) end
      from bowen_private.dm_messages q where q.id=m.reply_to_id and q.thread_id=m.thread_id
      and q.created_at>=bowen_private.chat_history_cutoff()),'原消息不可用') end)
$$;
revoke all on function bowen_private.direct_message_actions_row(bowen_private.dm_messages,uuid) from public,anon,authenticated,service_role;

create or replace function public.bowen_direct_message_actions(op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); room uuid; target uuid; quoted uuid;
 rowdata bowen_private.dm_messages; before_send bowen_private.dm_messages; prev jsonb; main_rows jsonb; change_rows jsonb; content text;
begin
 if actor is null or not exists(select 1 from auth.users u join public.profiles a on a.id=u.id
   where u.id=actor and u.email_confirmed_at is not null and a.username is not null)
 then return jsonb_build_object('status','login'); end if;
 if op is null or op not in ('thread','send','edit','recall') then return jsonb_build_object('status','invalid'); end if;
  room=(p->>'id')::uuid;
  if room is null then return jsonb_build_object('status','invalid'); end if;
  if not exists(select 1 from bowen_private.dm_threads t where t.id=room and actor in(t.first_user,t.second_user))
   then return jsonb_build_object('status','missing'); end if;
 if op='thread' then
  prev=public.bowen_direct_message_op(op,p);
  if prev->>'status'<>'ok' then return prev; end if;
  select coalesce(jsonb_agg(bowen_private.direct_message_actions_row(m,actor) order by x.n),'[]'::jsonb)
    into main_rows from jsonb_array_elements(prev->'messages') with ordinality x(item,n)
    join bowen_private.dm_messages m on m.id=(x.item->>'id')::uuid and m.thread_id=room
   where m.created_at>=bowen_private.chat_history_cutoff();
  if p ? 'before' then return prev||jsonb_build_object('messages',main_rows); end if;
  -- Older messages already held by a client may also change without moving the newest message ID.
  with recent as materialized (
   select m.id,greatest(m.edited_at,m.recalled_at) changed from bowen_private.dm_messages m
    where m.thread_id=room and m.created_at>=bowen_private.chat_history_cutoff()
     and (m.edited_at is not null or m.recalled_at is not null)
    order by changed desc,m.id desc limit 60
  ), affected as (
   select id,changed from recent union all
   select refs.id,recent.changed from recent cross join lateral (
    select m.id from bowen_private.dm_messages m where m.thread_id=room and m.reply_to_id=recent.id
     and m.created_at>=bowen_private.chat_history_cutoff() limit 60
   ) refs
  ), bounded as (
   select id,max(changed) changed from affected group by id order by changed desc,id desc limit 60
  )
  select coalesce(jsonb_agg(bowen_private.direct_message_actions_row(m,actor) order by x.changed desc,x.id desc),'[]'::jsonb)
    into change_rows from bounded x join bowen_private.dm_messages m on m.id=x.id and m.thread_id=room;
  return prev||jsonb_build_object('messages',main_rows,'changes',change_rows);
 end if;
 if op='send' then
  target=(p->>'message')::uuid;
  quoted=(p->>'reply_to_id')::uuid;
  if target is null or quoted=target then return jsonb_build_object('status','invalid'); end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text||':'||room::text||':'||target::text,651031));
  select m.* into before_send from bowen_private.dm_messages m where m.id=target and m.thread_id=room and m.sender_id=actor;
  if before_send.id is not null and before_send.reply_to_id is distinct from quoted
   then return jsonb_build_object('status','invalid'); end if;
  if quoted is not null and not exists(select 1 from bowen_private.dm_messages m
    where m.id=quoted and m.thread_id=room and m.created_at>=bowen_private.chat_history_cutoff())
   then return jsonb_build_object('status','missing'); end if;
  prev=public.bowen_direct_message_op(op,p-'reply_to_id');
  if prev->>'status'<>'ok' then return prev; end if;
  if quoted is not null then
   update bowen_private.dm_messages m set reply_to_id=quoted where m.id=target and m.thread_id=room and m.sender_id=actor
     and m.reply_to_id is null and m.recalled_at is null;
  end if;
  select m.* into rowdata from bowen_private.dm_messages m where m.id=target and m.thread_id=room;
  if rowdata.id is null or rowdata.reply_to_id is distinct from quoted then return jsonb_build_object('status','invalid'); end if;
  return prev||jsonb_build_object('message',bowen_private.direct_message_actions_row(rowdata,actor));
 end if;
 target=(p->>'message_id')::uuid;
 if target is null then return jsonb_build_object('status','invalid'); end if;
 select m.* into rowdata from bowen_private.dm_messages m
   where m.id=target and m.thread_id=room and m.sender_id=actor
     and m.created_at>=bowen_private.chat_history_cutoff() for update;
 if rowdata.id is null then return jsonb_build_object('status','missing'); end if;
 if rowdata.recalled_at is not null then
  if op='edit' then return jsonb_build_object('status','denied'); end if;
 elsif left(rowdata.body,2)='[[' or rowdata.body in ('[照片]','[图片]','[转账]','[语音]') then
  return jsonb_build_object('status','denied');
 elsif op='edit' then
  if jsonb_typeof(p->'body') is distinct from 'string' then return jsonb_build_object('status','invalid'); end if;
  content=btrim(p->>'body');
  if char_length(content) not between 1 and 1000 or left(content,2)='[[' or content in ('[照片]','[图片]','[转账]','[语音]') then return jsonb_build_object('status','invalid'); end if;
  update bowen_private.dm_messages m set body=content,edited_at=clock_timestamp() where m.id=target and m.thread_id=room
   and m.body is distinct from content;
 else
  update bowen_private.dm_messages m set body='消息已撤回',recalled_at=clock_timestamp(), reply_to_id=null
   where m.id=target and m.thread_id=room;
 end if;
 select m.* into rowdata from bowen_private.dm_messages m where m.id=target and m.thread_id=room;
 return jsonb_build_object('status','ok','id',rowdata.id,'message',bowen_private.direct_message_actions_row(rowdata,actor));
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
 return jsonb_build_object('status','invalid');
end $$;
revoke all on function public.bowen_direct_message_actions(text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_direct_message_actions(text,jsonb) to authenticated;

alter table bowen_private.ai_chat_history
 add column if not exists reply_to_id uuid,
 add column if not exists edited_at timestamptz,
 add column if not exists recalled_at timestamptz;
create index if not exists ai_chat_changes on bowen_private.ai_chat_history (owner_id,peer, (greatest(edited_at,recalled_at)) desc)
 where edited_at is not null or recalled_at is not null;
create index if not exists ai_chat_changes_reply on bowen_private.ai_chat_history (owner_id,peer, reply_to_id) where reply_to_id is not null;

create or replace function bowen_private.ai_message_actions_row(m bowen_private.ai_chat_history, actor uuid)
returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object(
  'id',m.id,'body',case when m.recalled_at is not null then '消息已撤回' else m.body end,
  'mine',m.mine,'created_at',m.created_at,'reply_to_id',m.reply_to_id,
  'edited_at',m.edited_at,'recalled_at',m.recalled_at,'reply_preview',
  case when m.recalled_at is not null or m.reply_to_id is null then null else coalesce(
   (select case when q.recalled_at is not null then '消息已撤回'
               when left(q.body,2)='[[' then '[附件]'
               else left(regexp_replace(q.body,'[[:space:]]+',' ','g'),120) end
      from bowen_private.ai_chat_history q where q.id=m.reply_to_id and q.owner_id=m.owner_id and q.peer=m.peer
      and q.created_at>=bowen_private.chat_history_cutoff()),'原消息不可用') end)
$$;
revoke all on function bowen_private.ai_message_actions_row(bowen_private.ai_chat_history,uuid) from public,anon,authenticated,service_role;

create or replace function public.bowen_ai_message_actions(op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); room text:=p->>'peer'; target uuid; quoted uuid;
 rowdata bowen_private.ai_chat_history; before_send bowen_private.ai_chat_history; prev jsonb; main_rows jsonb; change_rows jsonb; content text;
begin
 if actor is null or not exists(select 1 from auth.users u join public.profiles a on a.id=u.id
   where u.id=actor and u.email_confirmed_at is not null and a.username is not null)
 then return jsonb_build_object('status','login'); end if;
 if op is null or op not in ('list','append','edit','recall') then return jsonb_build_object('status','invalid'); end if;
  if room is null or room not in ('help','avatar') then return jsonb_build_object('status','invalid'); end if;
 if op='list' then
  prev=public.bowen_ai_history_op(op,p);
  if prev->>'status'<>'ok' then return prev; end if;
  select coalesce(jsonb_agg(bowen_private.ai_message_actions_row(m,actor) order by x.n),'[]'::jsonb)
    into main_rows from jsonb_array_elements(prev->'messages') with ordinality x(item,n)
    join bowen_private.ai_chat_history m on m.id=(x.item->>'id')::uuid and m.owner_id=actor and m.peer=room
   where m.created_at>=bowen_private.chat_history_cutoff();
  if p ? 'before' then return prev||jsonb_build_object('messages',main_rows); end if;
  -- Older messages already held by a client may also change without moving the newest message ID.
  with recent as materialized (
   select m.id,greatest(m.edited_at,m.recalled_at) changed from bowen_private.ai_chat_history m
    where m.owner_id=actor and m.peer=room and m.created_at>=bowen_private.chat_history_cutoff()
     and (m.edited_at is not null or m.recalled_at is not null)
    order by changed desc,m.id desc limit 60
  ), affected as (
   select id,changed from recent union all
   select refs.id,recent.changed from recent cross join lateral (
    select m.id from bowen_private.ai_chat_history m where m.owner_id=actor and m.peer=room and m.reply_to_id=recent.id
     and m.created_at>=bowen_private.chat_history_cutoff() limit 60
   ) refs
  ), bounded as (
   select id,max(changed) changed from affected group by id order by changed desc,id desc limit 60
  )
  select coalesce(jsonb_agg(bowen_private.ai_message_actions_row(m,actor) order by x.changed desc,x.id desc),'[]'::jsonb)
    into change_rows from bounded x join bowen_private.ai_chat_history m on m.id=x.id and m.owner_id=actor and m.peer=room;
  return prev||jsonb_build_object('messages',main_rows,'changes',change_rows);
 end if;
 if op='append' then
  target=(p->>'id')::uuid;
  quoted=(p->>'reply_to_id')::uuid;
  if target is null or quoted=target then return jsonb_build_object('status','invalid'); end if;
  if coalesce(p->>'mine','')<>'true' and quoted is not null then return jsonb_build_object('status','invalid'); end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text||':'||room::text||':'||target::text,651031));
  select m.* into before_send from bowen_private.ai_chat_history m where m.id=target and m.owner_id=actor and m.peer=room and m.mine;
  if before_send.id is not null and before_send.reply_to_id is distinct from quoted
   then return jsonb_build_object('status','invalid'); end if;
  if quoted is not null and not exists(select 1 from bowen_private.ai_chat_history m
    where m.id=quoted and m.owner_id=actor and m.peer=room and m.created_at>=bowen_private.chat_history_cutoff())
   then return jsonb_build_object('status','missing'); end if;
  prev=public.bowen_ai_history_op(op,p-'reply_to_id');
  if prev->>'status'<>'ok' then return prev; end if;
  if quoted is not null then
   update bowen_private.ai_chat_history m set reply_to_id=quoted where m.id=target and m.owner_id=actor and m.peer=room and m.mine
     and m.reply_to_id is null and m.recalled_at is null;
  end if;
  select m.* into rowdata from bowen_private.ai_chat_history m where m.id=target and m.owner_id=actor and m.peer=room;
  if rowdata.id is null or rowdata.reply_to_id is distinct from quoted then return jsonb_build_object('status','invalid'); end if;
  return prev||jsonb_build_object('message',bowen_private.ai_message_actions_row(rowdata,actor));
 end if;
 target=(p->>'message_id')::uuid;
 if target is null then return jsonb_build_object('status','invalid'); end if;
 select m.* into rowdata from bowen_private.ai_chat_history m
   where m.id=target and m.owner_id=actor and m.peer=room and m.mine
     and m.created_at>=bowen_private.chat_history_cutoff() for update;
 if rowdata.id is null then return jsonb_build_object('status','missing'); end if;
 if rowdata.recalled_at is not null then
  if op='edit' then return jsonb_build_object('status','denied'); end if;
 elsif left(rowdata.body,2)='[[' or rowdata.body in ('[照片]','[图片]','[转账]','[语音]') then
  return jsonb_build_object('status','denied');
 elsif op='edit' then
  if jsonb_typeof(p->'body') is distinct from 'string' then return jsonb_build_object('status','invalid'); end if;
  content=btrim(p->>'body');
  if char_length(content) not between 1 and 12000 or left(content,2)='[[' or content in ('[照片]','[图片]','[转账]','[语音]') then return jsonb_build_object('status','invalid'); end if;
  update bowen_private.ai_chat_history m set body=content,edited_at=clock_timestamp() where m.id=target and m.owner_id=actor and m.peer=room
   and m.body is distinct from content;
 else
  update bowen_private.ai_chat_history m set body='消息已撤回',recalled_at=clock_timestamp(), reply_to_id=null
   where m.id=target and m.owner_id=actor and m.peer=room;
 end if;
 select m.* into rowdata from bowen_private.ai_chat_history m where m.id=target and m.owner_id=actor and m.peer=room;
 return jsonb_build_object('status','ok','id',rowdata.id,'message',bowen_private.ai_message_actions_row(rowdata,actor));
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
 return jsonb_build_object('status','invalid');
end $$;
revoke all on function public.bowen_ai_message_actions(text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.bowen_ai_message_actions(text,jsonb) to authenticated;
commit;
