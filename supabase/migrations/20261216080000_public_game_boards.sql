begin;

-- Read-only projection: no raw identifiers, profiles, rooms or scores other than
-- the named board. The optional personal row is bound solely to the JWT.
create or replace function public.tong_public_game_board(p_mode text, p_game text)
returns jsonb
language sql stable security definer
set search_path = ''
as $$
 with candidates as (
  select s.user_id as player, s.score, s.achieved_at
  from public.game_scores s
  where p_mode='solo' and p_game in ('thunder','snake','blocks','bricks','merge','sudoku') and s.game_key=p_game
  union all
  select r.actor, r.rating, null::timestamptz
  from public.tong_game_ratings r
  where p_mode='online' and p_game in ('gomoku','tictactoe','connect4','reversi','memory','landlord') and r.game=p_game
 ), ranked as (
  select c.player, p.nickname, c.score,
   row_number() over (order by c.score desc, c.achieved_at, c.player) as rank
  from candidates c
  join public.profiles p on p.id=c.player
  join auth.users u on u.id=p.id
  where p.username is not null and btrim(p.nickname)<>''
    and u.email_confirmed_at is not null and not u.is_anonymous
    and u.deleted_at is null and (u.banned_until is null or u.banned_until<=now())
 ), top_ten as (
  select rank,nickname,score from ranked order by rank limit 10
 )
 select jsonb_build_object(
  'rows',coalesce((select jsonb_agg(to_jsonb(t) order by t.rank) from top_ten t),'[]'::jsonb),
  'self',(select jsonb_build_object('rank',r.rank,'score',r.score) from ranked r where r.player=(select auth.uid()))
 );
$$;

revoke all on function public.tong_public_game_board(text,text) from public,anon,authenticated,service_role;
grant execute on function public.tong_public_game_board(text,text) to anon,authenticated;
notify pgrst, 'reload schema';
commit;
