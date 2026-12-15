-- Local/staging migration. Never deploy without release approval.
create table if not exists public.tong_game_rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[A-Z0-9]{12}$'),
  game text not null check(game in ('gomoku','tictactoe','connect4','reversi','memory','landlord')),
  seats integer not null check(seats in (2,3)),
  ranked boolean not null default true,
  access text not null default 'private' check(access in ('private','public')),
  users uuid[] not null,
  invited uuid,
  phase text not null default 'lobby' check(phase in ('lobby','playing','won','draw')),
  state jsonb,
  revision integer not null default 0,
  rank_result jsonb,
  created_at timestamptz not null default clock_timestamp(),
  expires_at timestamptz not null default clock_timestamp()+ interval '1 hour',
  check(cardinality(users) between 1 and seats)
);
create index if not exists tong_game_rooms_active_owner on public.tong_game_rooms((users[1]),expires_at);
create table if not exists public.tong_game_ratings (
  game text not null,
  actor uuid not null,
  rating integer not null default 0 check(rating>=0),
  played integer not null default 0,
  primary key(game,actor)
);
create table if not exists public.tong_game_rank_events (
  room_id uuid not null references public.tong_game_rooms(id),
  game text not null,
  low_key uuid not null,
  high_key uuid not null,
  day_key date not null,
  deltas integer[] not null,
  primary key(room_id,low_key,high_key)
);
create index if not exists tong_game_rank_pair on public.tong_game_rank_events(game,low_key,high_key,day_key);
alter table public.tong_game_rooms enable row level security;
alter table public.tong_game_ratings enable row level security;
alter table public.tong_game_rank_events enable row level security;
revoke all on public.tong_game_rooms,public.tong_game_ratings,public.tong_game_rank_events from public,anon,authenticated;
create or replace function public.tong_game_op(p_actor uuid,p_action text,p jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,pg_temp as $game$
declare
 r public.tong_game_rooms%rowtype; current_user_seat integer;
 game_name text; capacity integer; is_rank boolean; invite uuid; rev integer; st jsonb;
 terminal text; winner integer; turns integer; result jsonb; rating_a integer; rating_b integer;
 a uuid; b uuid; low_id uuid; high_id uuid; day_now date; score numeric; expected numeric; delta integer; k integer;
 idx integer; num integer; x integer; y integer; a_score integer; b_score integer;
 ids uuid[]; balances integer[]; initial_balances integer[]; shifts integer[]; checked_pairs integer;
 won_side text; host_side integer;
begin
 if p_actor is null then return jsonb_build_object('error','login'); end if;
 if p_action='rank' then
   return jsonb_build_object('rating',coalesce((select rating from public.tong_game_ratings where actor=p_actor and game=p->>'game'),0),
     'played',coalesce((select played from public.tong_game_ratings where actor=p_actor and game=p->>'game'),0),
     'position',1+(select count(*) from public.tong_game_ratings rr where rr.game=p->>'game' and rr.rating>coalesce((select rating from public.tong_game_ratings where actor=p_actor and game=p->>'game'),0)));
 end if;
 if p_action in ('create','match') then
   game_name:=p->>'game';capacity:=(p->>'seats')::int;is_rank:=true;
   invite:=case when p_action='create' then (p->>'invited')::uuid else null end;
   if not coalesce(((game_name in ('gomoku','memory') and capacity in (2,3))
     or (game_name in ('connect4','tictactoe','reversi') and capacity=2) or (game_name='landlord' and capacity=3)),false)
     or invite=p_actor
   then return jsonb_build_object('error','invalid'); end if;
   perform pg_advisory_xact_lock(hashtextextended('tong-game-create:'||p_actor::text,0));
   if p_action='match' then
      perform pg_advisory_xact_lock(hashtextextended('tong-game-queue:'||game_name||':'||capacity,0));
      select * into r from public.tong_game_rooms where access='public' and game=game_name and seats=capacity and
         p_actor=any(users) and phase='lobby' and expires_at>clock_timestamp()
         order by created_at desc limit 1;
      if found then return to_jsonb(r); end if;
      select * into r from public.tong_game_rooms where access='public' and game=game_name and seats=capacity and
         not(p_actor=any(users)) and phase='lobby' and cardinality(users)<seats and expires_at>clock_timestamp()
         order by created_at limit 1 for update;
      if found then
         update public.tong_game_rooms set users=array_append(users,p_actor),revision=revision+1 where id=r.id returning * into r;
         return to_jsonb(r);
      end if;
   end if;
   if (select count(*) from public.tong_game_rooms where users[1]=p_actor and expires_at>clock_timestamp() and phase in ('lobby','playing'))>=12
   then return jsonb_build_object('error','limit'); end if;
   insert into public.tong_game_rooms(code,game,seats,ranked,access,users,invited,expires_at)
     values(p->>'code',game_name,capacity,is_rank,case when p_action='match' then 'public' else 'private' end,array[p_actor],invite,
            clock_timestamp()+case when p_action='match' then interval '90 seconds' else interval '1 hour' end)
     returning * into r;
   return to_jsonb(r);
 end if;
 if p_action='join' then
   select * into r from public.tong_game_rooms where code=p->>'code' for update;
 else
   select * into r from public.tong_game_rooms where id=(p->>'room')::uuid for update;
 end if;
 if not found or (r.expires_at<=clock_timestamp() and r.phase in ('lobby','playing')) then return jsonb_build_object('error','missing'); end if;
 current_user_seat:=array_position(r.users,p_actor)-1;
 if p_action='join' then
   if current_user_seat is not null then return to_jsonb(r); end if;
   if r.invited is not null and cardinality(r.users)=1 and r.invited<>p_actor then return jsonb_build_object('error','missing'); end if;
   if r.phase<>'lobby' or cardinality(r.users)>=r.seats then return jsonb_build_object('error','full'); end if;
   update public.tong_game_rooms set users=array_append(users,p_actor),revision=revision+1 where id=r.id returning * into r;
   return to_jsonb(r);
 end if;
 if current_user_seat is null then return jsonb_build_object('error','missing'); end if;
 if p_action='get' then
   if r.access='public' and r.phase='lobby' and r.expires_at<clock_timestamp()+interval '45 seconds' then
      update public.tong_game_rooms set expires_at=clock_timestamp()+interval '90 seconds'
       where id=r.id returning * into r;
   end if;
   return to_jsonb(r);
 end if;
 if p_action='cancel' then
   if r.phase<>'lobby' then return jsonb_build_object('error','turn'); end if;
   if cardinality(r.users)=1 then
      update public.tong_game_rooms set expires_at=clock_timestamp(),revision=revision+1 where id=r.id returning * into r;
   else
      update public.tong_game_rooms set users=array_remove(users,p_actor),revision=revision+1 where id=r.id returning * into r;
   end if;
   return jsonb_build_object('cancelled',true);
 end if;
 if p_action not in ('start','move') then return jsonb_build_object('error','invalid'); end if;
 rev:=(p->>'revision')::int;
 if rev is distinct from r.revision then return jsonb_build_object('error','stale'); end if;
 st:=p->'state';terminal:=st->>'status';
 if jsonb_typeof(st) is distinct from 'object' or (st->>'game') is distinct from r.game
    or (st->>'players')::int is distinct from r.seats or terminal not in ('playing','won','draw')
 then return jsonb_build_object('error','invalid'); end if;
 if p_action='start' then
   if r.phase<>'lobby' or cardinality(r.users)<>r.seats then return jsonb_build_object('error','waiting'); end if;
   if terminal<>'playing' then return jsonb_build_object('error','invalid'); end if;
 else
   if r.phase<>'playing' or (r.state->>'turn')::int is distinct from current_user_seat then return jsonb_build_object('error','turn'); end if;
 end if;
 if terminal='won' and r.game<>'landlord' and (coalesce((st->>'winner')::int,-1)<0 or (st->>'winner')::int>=r.seats)
 then return jsonb_build_object('error','invalid'); end if;
 -- Only the service role may call this RPC. It supplies state checked by the rules engine.
 -- The database independently serializes turns and rank settlement.
 if terminal in ('won','draw') and r.ranked then
   turns:=(st->>'ply')::int;winner:=(st->>'winner')::int;num:=r.seats;
   won_side:=st->>'winningSide';host_side:=coalesce((st->>'landlord')::int,-1);
   day_now:=(clock_timestamp() at time zone 'Asia/Shanghai')::date;
   if (r.game='landlord' and terminal='draw') or turns<4 then
       result:=jsonb_build_object('eligible',false,'reason','no_play');
   else
      -- One transaction lock per game avoids cyclic locks across overlapping 3-player matchups.
      perform pg_advisory_xact_lock(hashtextextended('tong-game-rank:'||r.game,0));
      checked_pairs:=0;
      for x in 1..(num-1) loop for y in x+1..num loop
         a:=r.users[x];b:=r.users[y];low_id:=least(a,b);high_id:=greatest(a,b);
         if (select count(*) from public.tong_game_rank_events where game=r.game and low_key=low_id and high_key=high_id and day_key=day_now)>=3
         then checked_pairs:=checked_pairs+1; end if;
      end loop;end loop;
      if checked_pairs>0 then
         result:=jsonb_build_object('eligible',false,'reason','pair_limit');
      else
         select array_agg(u order by u) into ids from unnest(r.users) u;
         insert into public.tong_game_ratings(game,actor) select r.game,u from unnest(ids) u on conflict do nothing;
         perform 1 from public.tong_game_ratings where game=r.game and actor=any(ids) order by actor for update;
         select array_agg(rr.rating order by pos) into balances from unnest(r.users) with ordinality AS mm(u,pos)
             join public.tong_game_ratings rr on rr.game=r.game and rr.actor=mm.u;
         initial_balances:=balances;shifts:=array_fill(0,array[num]);
         k:=24+least(8,greatest(0,turns-case r.game when 'gomoku' then 9 when 'connect4' then 7 else 5 end)/2);
         for x in 1..(num-1) loop for y in x+1..num loop
            a:=r.users[x];b:=r.users[y];low_id:=least(a,b);high_id:=greatest(a,b);
            a_score:=case when terminal='draw' then 0 when r.game='landlord' then
                 case when (x-1=host_side and won_side='landlord') or (x-1<>host_side and won_side='farmers') then 1 else 0 end
                 when x-1=winner then 1 else 0 end;
            b_score:=case when terminal='draw' then 0 when r.game='landlord' then
                 case when (y-1=host_side and won_side='landlord') or (y-1<>host_side and won_side='farmers') then 1 else 0 end
                 when y-1=winner then 1 else 0 end;
            expected:=1/(1+power(10::numeric,(initial_balances[y]-initial_balances[x])/400.0));
            score:=case when a_score=b_score then 0.5 when a_score>b_score then 1 else 0 end;
            delta:=case when num=3 and terminal<>'draw' and a_score=b_score then 0 else
                round((k::numeric/(num-1))*(score-expected))::int end;
            shifts[x]:=shifts[x]+delta;shifts[y]:=shifts[y]-delta;
            insert into public.tong_game_rank_events(room_id,game,low_key,high_key,day_key,deltas)
                values(r.id,r.game,low_id,high_id,day_now,case when a=low_id then array[delta,-delta] else array[-delta,delta] end);
         end loop;end loop;
         for idx in 1..num loop
            if shifts[idx]<0 then
               if initial_balances[idx]<=1000 or (r.game='landlord' and idx-1=host_side) then
                 shifts[idx]:=0;
               else
                 if r.game='landlord' then shifts[idx]:=round(shifts[idx]*1.5)::int;end if;
                 shifts[idx]:=greatest(shifts[idx],1000-initial_balances[idx]);
               end if;
            end if;
            balances[idx]:=initial_balances[idx]+shifts[idx];
            update public.tong_game_ratings set rating=balances[idx],played=played+1 where game=r.game and actor=r.users[idx];
         end loop;
         result:=jsonb_build_object('eligible',true,'deltas',shifts,'ratings',balances);
      end if;
   end if;
 end if;
 update public.tong_game_rooms set state=st,phase=terminal,rank_result=result,
   revision=revision+1,expires_at=clock_timestamp()+interval '1 day' where id=r.id returning * into r;
 return to_jsonb(r);
end
$game$;
revoke all on function public.tong_game_op(uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.tong_game_op(uuid,text,jsonb) to service_role;
