begin;

-- Separate from public guestbook. A reporter creates a ticket and can read only
-- their own; administrators can read and triage all. No public access.
create table public.feedback (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  category text not null check (category in ('suggestion','bug','complaint')),
  subject text not null check (char_length(btrim(subject)) between 1 and 100),
  body text not null check (char_length(btrim(body)) between 1 and 3000),
  status text not null default 'new' check (status in ('new','in_review','resolved','closed')),
  created_at timestamptz not null default now()
);
create index feedback_inbox on public.feedback (status, created_at desc, id);
create index feedback_reporter on public.feedback (reporter_id, created_at desc);
alter table public.feedback enable row level security;
revoke all on public.feedback from public, anon, authenticated;
grant all on public.feedback to service_role;
grant select on public.feedback to authenticated;
grant insert(category,subject,body),update(status) on public.feedback to authenticated;
create policy feedback_read on public.feedback for select to authenticated
  using (reporter_id=(select auth.uid()) or (select bowen_private.is_admin()));
create policy feedback_create on public.feedback for insert to authenticated
  with check (reporter_id=(select auth.uid()) and status='new');
create policy feedback_triage on public.feedback for update to authenticated
  using ((select bowen_private.is_admin())) with check ((select bowen_private.is_admin()));

-- Internal committed-insert signal. Only a ticket ID is emitted, never the body.
-- An external notification still requires a hosted event bridge and verified delivery.
create function bowen_private.feedback_created() returns trigger
  language plpgsql set search_path = ''
as $$begin
  perform pg_catalog.pg_notify('bowen_feedback_created',new.id::text);
  return new;
end$$;
revoke all on function bowen_private.feedback_created() from public, anon, authenticated;
create trigger feedback_added after insert on public.feedback
  for each row execute function bowen_private.feedback_created();

commit;
