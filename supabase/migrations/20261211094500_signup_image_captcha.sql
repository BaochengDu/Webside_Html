-- Apply first without enabling the Auth hook. See RELEASE.md for ordering.
begin;
create schema if not exists bowen_signup_private;
revoke all on schema bowen_signup_private from public, anon, authenticated;
create table if not exists bowen_signup_private.challenges (
 id uuid primary key, client text not null, answer text not null,
 issued timestamptz not null default now(), spent boolean not null default false
);
create index if not exists signup_challenges_client_time on bowen_signup_private.challenges(client,issued);
create index if not exists signup_challenges_time on bowen_signup_private.challenges(issued);
create table if not exists bowen_signup_private.tickets (
 digest text primary key, issued timestamptz not null default now()
);
create index if not exists signup_tickets_time on bowen_signup_private.tickets(issued);
alter table bowen_signup_private.challenges enable row level security;
alter table bowen_signup_private.tickets enable row level security;
revoke all on all tables in schema bowen_signup_private from public, anon, authenticated;

create or replace function public.bowen_issue_signup_challenge(p_id uuid,p_client text,p_answer text)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if p_client is null or p_answer is null or p_client !~ '^[0-9a-f]{64}$' or p_answer !~ '^[0-9a-f]{64}$' then return false; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_client,45369));
 if (select count(*) from bowen_signup_private.challenges where client=p_client and issued>now()-interval '10 minutes')>=12 then return false; end if;
 delete from bowen_signup_private.challenges where issued<now()-interval '10 minutes';
 delete from bowen_signup_private.tickets where issued<now()-interval '2 minutes';
 insert into bowen_signup_private.challenges(id,client,answer) values(p_id,p_client,p_answer);
 return true;
end;$$;

create or replace function public.bowen_verify_signup_challenge(p_id uuid,p_client text,p_answer text,p_ticket text)
returns boolean language plpgsql security definer set search_path='' as $$
declare saved text;
begin
 if p_ticket is null or p_ticket !~ '^[0-9a-f]{64}$' then return false; end if;
 update bowen_signup_private.challenges set spent=true
 where id=p_id and client=p_client and not spent and issued>now()-interval '3 minutes'
 returning answer into saved;
 if saved is distinct from p_answer or saved is null then return false; end if;
 insert into bowen_signup_private.tickets(digest) values(p_ticket);
 return true;
end;$$;

create or replace function public.bowen_signup_captcha_hook(event jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare proof text := event#>>'{user,user_metadata,bowen_signup_ticket}';
begin
 if proof is not null and proof ~ '^[a-f0-9]{64}$' then
  delete from bowen_signup_private.tickets
   where digest=pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(proof,'UTF8')),'hex') and issued>now()-interval '2 minutes';
  if found then return '{}'::jsonb; end if;
 end if;
 return pg_catalog.jsonb_build_object('error',pg_catalog.jsonb_build_object('http_code',403,'message','请先完成注册页的图形验证。'));
end;$$;

revoke all on function public.bowen_issue_signup_challenge(uuid,text,text),public.bowen_verify_signup_challenge(uuid,text,text,text),public.bowen_signup_captcha_hook(jsonb) from public, anon, authenticated, service_role;
grant execute on function public.bowen_issue_signup_challenge(uuid,text,text),public.bowen_verify_signup_challenge(uuid,text,text,text) to service_role;
grant execute on function public.bowen_signup_captcha_hook(jsonb) to supabase_auth_admin;
commit;
