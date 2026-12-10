create table if not exists bowen_private.id_login_windows (
  bucket text primary key check(bucket ~ '^[0-9a-f]{64}$'),
  window_start timestamptz not null,
  attempts integer not null check(attempts between 1 and 36)
);
alter table bowen_private.id_login_windows enable row level security;
revoke all on bowen_private.id_login_windows from public,anon,authenticated;

create or replace function bowen_private.id_login_allow(p_bucket text,p_max integer)
returns boolean language plpgsql set search_path='' as $$
declare t timestamptz:=date_bin(interval '10 minutes',clock_timestamp(),timestamptz '2026-01-01 00:00:00+00');
begin
  insert into bowen_private.id_login_windows as w(bucket,window_start,attempts)
  values(p_bucket,t,1)
  on conflict(bucket) do update
    set window_start=t,attempts=case when w.window_start=t then w.attempts+1 else 1 end
  where w.window_start<t or (w.window_start=t and w.attempts<p_max);
  return found;
end;
$$;
revoke all on function bowen_private.id_login_allow(text,integer) from public,anon,authenticated;

create or replace function public.bowen_resolve_account_login(p_name text,p_ip text,p_pair text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare address text;
begin
  if p_name is null or p_name !~ '^[a-z0-9_]{3,32}$'
    or p_ip is null or p_ip !~ '^[0-9a-f]{64}$'
    or p_pair is null or p_pair !~ '^[0-9a-f]{64}$' or p_ip=p_pair then
    return jsonb_build_object('allowed',false);
  end if;
  if not bowen_private.id_login_allow(p_ip,36) or not bowen_private.id_login_allow(p_pair,8) then
    return jsonb_build_object('allowed',false);
  end if;
  if random()<0.01 then
    delete from bowen_private.id_login_windows where window_start<now()-interval '1 day';
  end if;
  select u.email into address from public.profiles p join auth.users u on u.id=p.id
    where p.username=p_name and u.email_confirmed_at is not null;
  return jsonb_build_object('allowed',true,'email',address);
end;
$$;
revoke all on function public.bowen_resolve_account_login(text,text,text) from public,anon,authenticated;
grant execute on function public.bowen_resolve_account_login(text,text,text) to service_role;

create or replace function bowen_private.freeze_account_username()
returns trigger language plpgsql set search_path='' as $$
begin
  if old.username is not null and new.username is distinct from old.username then
    raise exception 'account username is permanent' using errcode='23514';
  end if;
  return new;
end;
$$;
revoke all on function bowen_private.freeze_account_username() from public,anon,authenticated;
drop trigger if exists bowen_account_username_permanent on public.profiles;
create trigger bowen_account_username_permanent before update of username on public.profiles
for each row execute function bowen_private.freeze_account_username();

create or replace function public.bowen_save_nickname(p_nickname text)
returns text language plpgsql security invoker set search_path='' as $$
declare saved text;
begin
  if p_nickname is null or char_length(btrim(p_nickname)) not between 1 and 40 then
    raise exception 'invalid nickname' using errcode='22023';
  end if;
  update public.profiles set nickname=btrim(p_nickname)
    where id=auth.uid() and username is not null
    returning nickname into saved;
  return saved;
end;
$$;
revoke all on function public.bowen_save_nickname(text) from public,anon,authenticated;
grant execute on function public.bowen_save_nickname(text) to authenticated;
