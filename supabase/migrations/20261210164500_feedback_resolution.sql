begin;

alter table public.feedback
  add column if not exists resolution_reply text
    check(resolution_reply is null or (char_length(resolution_reply) between 1 and 3000 and resolution_reply ~ '[^[:space:]]')),
  add column if not exists resolved_at timestamptz;
-- Keep historical resolved tickets readable even if they predate required replies.
-- Ordinary accounts keep feedback insert/read privileges, but all status
-- mutations now go through the authenticated staff RPC.
revoke update(status) on public.feedback from authenticated;

create or replace function public.bowen_feedback_list(p_scope text default 'auto')
returns table (
  id uuid, category text, subject text, body text, status text, created_at timestamptz,
  reporter_username text, resolution_reply text, resolved_at timestamptz
)
language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=auth.uid(); staff boolean;
begin
  if actor is null or not exists(
    select 1 from auth.users u join public.profiles p on p.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and p.username is not null
  ) then raise exception 'Sign-in required' using errcode='42501'; end if;
  if p_scope is null or p_scope not in ('auto','mine') then
    raise exception 'Invalid feedback scope' using errcode='22023';
  end if;

  staff:=coalesce(bowen_private.is_admin(),false);
  return query
    select f.id,f.category,f.subject,f.body,f.status,f.created_at,p.username,f.resolution_reply,f.resolved_at
    from public.feedback f join public.profiles p on p.id=f.reporter_id
    where f.reporter_id=actor or (staff and p_scope='auto')
    order by f.created_at desc,f.id desc
    limit 50;
end;
$$;

create or replace function public.bowen_feedback_status(p_id uuid,p_status text,p_reply text default null)
returns table(id uuid)
language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); normalized text;
begin
  if actor is null or not coalesce(bowen_private.is_admin(),false) or not exists(
    select 1 from auth.users u join public.profiles p on p.id=u.id
    where u.id=actor and u.email_confirmed_at is not null and p.username is not null
  ) then raise exception 'Staff only' using errcode='42501'; end if;
  if p_id is null or p_status is null or p_status not in ('new','in_review','resolved','closed') then
    raise exception 'Invalid feedback update' using errcode='22023';
  end if;
  if p_status='resolved' then
    normalized:=regexp_replace(p_reply,'^[[:space:]]+|[[:space:]]+$','','g');
    if normalized is null or char_length(normalized) not between 1 and 3000 then
      raise exception 'Resolution reply required (1–3000 characters)' using errcode='22023';
    end if;
    return query update public.feedback f set status=p_status,resolution_reply=normalized,resolved_at=now()
      where f.id=p_id returning f.id;
  else
    if p_reply is not null then raise exception 'Resolution reply is not allowed for this status' using errcode='22023'; end if;
    -- Keep the existing reply if staff later reopens or closes the ticket.
    return query update public.feedback f set status=p_status
      where f.id=p_id returning f.id;
  end if;
end;
$$;

revoke all on function public.bowen_feedback_list(text),public.bowen_feedback_status(uuid,text,text) from public,anon,authenticated;
grant execute on function public.bowen_feedback_list(text),public.bowen_feedback_status(uuid,text,text) to authenticated;

commit;
