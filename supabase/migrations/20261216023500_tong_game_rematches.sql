-- Online post-settlement readiness is separate from immutable match/rank history.
create table public.tong_game_rematches (
  source_room uuid primary key references public.tong_game_rooms(id),
  ready uuid[] not null default '{}'::uuid[],
  departed uuid[] not null default '{}'::uuid[],
  target_room uuid unique references public.tong_game_rooms(id),
  opened_at timestamptz not null default clock_timestamp(),
  expires_at timestamptz not null,
  check (cardinality(ready) <= 3 and cardinality(departed) <= 3),
  check (not (ready && departed)),
  check (source_room is distinct from target_room)
);
create index tong_game_rematch_queue on public.tong_game_rematches(opened_at, source_room)
where target_room is null and cardinality(ready) = 2 and cardinality(departed) = 1;
alter table public.tong_game_rematches enable row level security;
revoke all on public.tong_game_rematches from public,anon,authenticated;

create function public.tong_game_rematch(p_actor uuid,p_action text,p jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,pg_temp as $rematch$
declare
  src public.tong_game_rooms%rowtype;
  dst public.tong_game_rooms%rowtype;
  rm public.tong_game_rematches%rowtype;
  source_id uuid;
  game_name text;
  capacity integer;
  new_users uuid[];
  code_text text;
  launch_access text;
  requested_match boolean := p_action = 'match';
  consumed boolean := false;
  current_time_utc timestamptz;
  next_target uuid;
  attempt integer;
begin
  if p_actor is null then return jsonb_build_object('error','login'); end if;
  if p_action is null or p_action not in ('status','ready','leave','match')
      or jsonb_typeof(p) is distinct from 'object' then
    return jsonb_build_object('error','invalid');
  end if;
  code_text:=p->>'code';
  if p_action in ('ready','match') and
      not coalesce(code_text ~ '^[A-Z0-9]{12}$',false) then
    return jsonb_build_object('error','invalid');
  end if;
  if requested_match then
    game_name:=p->>'game';
    if not coalesce((p->>'seats') in ('2','3'),false) then
      return jsonb_build_object('error','invalid');
    end if;
    capacity:=(p->>'seats')::integer;
    if not coalesce(((game_name in ('gomoku','memory') and capacity in (2,3))
         or (game_name in ('connect4','tictactoe','reversi') and capacity=2)
         or (game_name='landlord' and capacity=3)),false) then
      return jsonb_build_object('error','invalid');
    end if;
  else
    if not coalesce((p->>'room') ~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',false) then
      return jsonb_build_object('error','invalid');
    end if;
    source_id:=(p->>'room')::uuid;
    -- The source match has finished: game, participants, and capacity are immutable.
    select * into src from public.tong_game_rooms where id=source_id;
    if not found or src.phase not in ('won','draw') or src.expires_at<=clock_timestamp()
        or cardinality(src.users)<>src.seats or not(p_actor=any(src.users)) then
      return jsonb_build_object('error','missing');
    end if;
    game_name:=src.game;
    capacity:=src.seats;
    if not coalesce(((game_name in ('gomoku','memory') and capacity in (2,3))
         or (game_name in ('connect4','tictactoe','reversi') and capacity=2)
         or (game_name='landlord' and capacity=3)),false) then
      return jsonb_build_object('error','missing');
    end if;
  end if;
  if p_action <> 'status' then
    -- Same order as tong_game_op('match'): actor first, then game/capacity queue.
    perform pg_advisory_xact_lock(hashtextextended('tong-game-create:'||p_actor::text,0));
    perform pg_advisory_xact_lock(hashtextextended('tong-game-queue:'||game_name||':'||capacity,0));
  end if;
  current_time_utc:=clock_timestamp();

  if requested_match then
    -- A retry/new tab must not reserve a second lobby for the same actor.
    select * into dst from public.tong_game_rooms
     where game=game_name and seats=capacity and access='public'
       and (phase='lobby' or (phase='playing' and created_at>current_time_utc-interval '15 seconds'))
       and p_actor=any(users) and expires_at>current_time_utc
     order by created_at desc limit 1;
    if found then return to_jsonb(dst); end if;

    -- Starting a new public search releases an unlaunched rematch reservation
    -- previously owned by this same account, including one in another tab.
    update public.tong_game_rematches m
      set ready=array_remove(m.ready,p_actor),departed=array_append(m.departed,p_actor)
      from public.tong_game_rooms s
      where s.id=m.source_room and s.game=game_name and s.seats=capacity
        and m.target_room is null and m.expires_at>current_time_utc and p_actor=any(m.ready);

    -- A two-person table never fills automatically: the sole remaining user must choose match.
    if capacity=2 then return public.tong_game_op(p_actor,'match',p); end if;
    -- Fill precisely the departed slot, never an undecided player's seat.
    select m.source_room into source_id
      from public.tong_game_rematches m
      join public.tong_game_rooms s on s.id=m.source_room
      where m.target_room is null and m.expires_at>current_time_utc
        and s.expires_at>current_time_utc and s.access='public' and s.game=game_name and s.seats=capacity
        and cardinality(m.ready)=2 and cardinality(m.departed)=1
        and not(p_actor=any(s.users))
        and not exists (
          select 1 from public.tong_game_rooms other where other.id<>s.id
           and other.game=game_name and other.seats=capacity and other.phase in ('lobby','playing')
           and other.expires_at>current_time_utc and other.users && m.ready
        )
      order by m.opened_at,m.source_room limit 1 for update of m;
    if not found then return public.tong_game_op(p_actor,'match',p); end if;
    select * into rm from public.tong_game_rematches where source_room=source_id;
    select * into src from public.tong_game_rooms where id=source_id;
    select array_agg(case when seat=any(rm.departed) then p_actor else seat end order by idx)
      into new_users from unnest(src.users) with ordinality as original(seat,idx);
    launch_access:='public';
  else
    if src.expires_at<=current_time_utc then return jsonb_build_object('error','missing'); end if;

    if p_action='status' then
      select * into rm from public.tong_game_rematches where source_room=source_id;
      if not found then
        return jsonb_build_object('ready',array_fill(false,array[capacity]),
          'present',array_fill(true,array[capacity]),'target',null,'solo',false);
      end if;
    else
      insert into public.tong_game_rematches(source_room,expires_at)
        values(source_id,least(src.expires_at,current_time_utc+interval '5 minutes'))
        on conflict do nothing;
      select * into rm from public.tong_game_rematches where source_room=source_id for update;
    end if;

    if rm.target_room is null and rm.expires_at<=current_time_utc then
      return jsonb_build_object('error','missing');
    end if;

    if rm.target_room is null and p_action='leave' and not(p_actor=any(rm.departed)) then
      update public.tong_game_rematches
        set ready=array_remove(ready,p_actor),departed=array_append(departed,p_actor)
        where source_room=source_id returning * into rm;
    elsif rm.target_room is null and p_action='ready' then
      if p_actor=any(rm.departed) then return jsonb_build_object('error','turn'); end if;
      if not(p_actor=any(rm.ready)) then
        -- At most one active rematch reservation for this actor. A stale
        -- settled view cannot enroll a user already in an active room in the same queue.
        if exists (
          select 1 from public.tong_game_rematches other
            join public.tong_game_rooms old on old.id=other.source_room
            where old.game=game_name and old.seats=capacity
              and other.source_room<>source_id and other.target_room is null
              and other.expires_at>current_time_utc and p_actor=any(other.ready)
        ) or exists (
          select 1 from public.tong_game_rooms other
            where other.id<>source_id and other.game=game_name and other.seats=capacity
              and other.phase in ('lobby','playing') and other.expires_at>current_time_utc
              and p_actor=any(other.users)
        ) then return jsonb_build_object('error','turn'); end if;
        update public.tong_game_rematches set ready=array_append(ready,p_actor)
          where source_room=source_id returning * into rm;
      end if;
      if cardinality(rm.ready)=capacity then
        new_users:=src.users;
        launch_access:=src.access;
      end if;
    end if;
  end if;

  if new_users is not null then
    -- Fresh room id preserves settlement/rank event idempotency and all previous seats.
    -- Code collisions are handled without changing the reservation or allocating twice.
    for attempt in 1..5 loop
      insert into public.tong_game_rooms(code,game,seats,ranked,access,users,expires_at)
        values(code_text,game_name,capacity,src.ranked,launch_access,new_users,
               current_time_utc+case when launch_access='public' then interval '90 seconds' else interval '1 hour' end)
        on conflict (code) do nothing returning * into dst;
      if found then consumed:=true;exit;end if;
      code_text:=upper(substr(replace(gen_random_uuid()::text,'-',''),1,12));
    end loop;
    if not consumed then return jsonb_build_object('error','limit'); end if;
    update public.tong_game_rematches set target_room=dst.id
      where source_room=source_id returning * into rm;
    if requested_match then return to_jsonb(dst); end if;
  end if;

  if rm.target_room is not null and not(p_actor=any(rm.departed)) then
    select id into next_target from public.tong_game_rooms where id=rm.target_room
      and p_actor=any(users) and expires_at>current_time_utc;
  end if;
  return jsonb_build_object(
    'ready',array(select seat=any(rm.ready) from unnest(src.users) with ordinality a(seat,idx) order by idx),
    'present',array(select not(seat=any(rm.departed)) from unnest(src.users) with ordinality a(seat,idx) order by idx),
    'target',next_target,
    'solo',cardinality(rm.departed)=capacity-1 and not(p_actor=any(rm.departed))
  );
end
$rematch$;
revoke all on function public.tong_game_rematch(uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.tong_game_rematch(uuid,text,jsonb) to service_role;
