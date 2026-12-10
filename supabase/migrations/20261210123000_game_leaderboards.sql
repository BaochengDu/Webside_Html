-- The public ranking remains read-only. Only the server can record a verified submission.
create table if not exists bowen_private.game_submission_window (
  user_id uuid not null references public.profiles(id) on delete cascade,
  game_key text not null check (game_key in ('thunder','snake','blocks','bricks','merge')),
  issued_ms bigint not null,
  submitted_at timestamptz not null,
  primary key(user_id,game_key)
);
alter table bowen_private.game_submission_window enable row level security;
revoke all on bowen_private.game_submission_window from public, anon, authenticated;

create or replace function public.bowen_submit_ranked_game(p_user uuid,p_game text,p_score integer,p_issued_ms bigint)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare accepted integer; best integer; t timestamptz:=clock_timestamp();
begin
 if p_game is null or p_game not in ('thunder','snake','blocks','bricks','merge')
    or p_score is null or p_score<1 or p_score>10000000
    or p_issued_ms is null or p_issued_ms > (extract(epoch from t)*1000)::bigint
    or p_issued_ms < (extract(epoch from t)*1000)::bigint - 7200000 then
   return jsonb_build_object('status','invalid');
 end if;
 if not exists(select 1 from auth.users u join public.profiles p on p.id=u.id
   where u.id=p_user and u.email_confirmed_at is not null and p.username is not null) then
   return jsonb_build_object('status','profile_required');
 end if;
 insert into bowen_private.game_submission_window as w(user_id,game_key,issued_ms,submitted_at)
 values(p_user,p_game,p_issued_ms,t)
 on conflict(user_id,game_key) do update set issued_ms=excluded.issued_ms,submitted_at=excluded.submitted_at
 where excluded.issued_ms>w.issued_ms and excluded.submitted_at>=w.submitted_at+interval '2 seconds';
 get diagnostics accepted=row_count;
 if accepted=0 then return jsonb_build_object('status','duplicate_or_wait'); end if;
 insert into public.game_scores as s(user_id,game_key,score,achieved_at)
 values(p_user,p_game,p_score,t)
 on conflict(user_id,game_key) do update set score=excluded.score,achieved_at=excluded.achieved_at
 where excluded.score>s.score;
 get diagnostics accepted=row_count;
 select s.score into best from public.game_scores s where s.user_id=p_user and s.game_key=p_game;
 return jsonb_build_object('status',case when accepted=1 then 'recorded' else 'kept' end,'best',best);
end;
$$;
revoke all on function public.bowen_submit_ranked_game(uuid,text,integer,bigint) from public, anon, authenticated;
grant execute on function public.bowen_submit_ranked_game(uuid,text,integer,bigint) to service_role;
