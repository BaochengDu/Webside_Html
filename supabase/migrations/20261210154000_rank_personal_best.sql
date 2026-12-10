begin;
create or replace function public.bowen_rank_personal_best(p_user uuid,p_game text)
returns integer language sql stable security definer set search_path=''
as $$select coalesce((select score from public.game_scores where user_id=p_user and game_key=p_game),0)$$;
revoke all on function public.bowen_rank_personal_best(uuid,text) from public,anon,authenticated;
grant execute on function public.bowen_rank_personal_best(uuid,text) to service_role;
commit;
