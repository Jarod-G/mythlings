-- Checks of the Arena (C5), in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
delete from public.arena_history;
delete from public.arena_fights;
delete from public.arena_players;

insert into auth.users (id) select ('00000000-0000-0000-0000-00000000a00' || n)::uuid
	from generate_series(1, 3) n;
insert into public.players (id) select ('00000000-0000-0000-0000-00000000a00' || n)::uuid
	from generate_series(1, 3) n;

create temp table body on commit drop as select jsonb_build_object(
	'version', 1, 'game_version', '9.0.0', 'c1_version', 5, 'team_power', 5000,
	'defense', (select jsonb_agg(jsonb_build_object('monster_id', 'monster_' || n, 'level', 1,
		'row', n % 2, 'col', n % 3)) from generate_series(0, 4) n)) as value;
grant select on body to authenticated;

-- Players 2 and 3 set a defense.
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000a002", "role": "authenticated"}';
do $$
begin
	assert public.arena_defense_set((select value from body)) ->> 'status' = 'ok', 'defense';
	assert public.arena_defense_set((select value || '{"team_power": 1}' from body))
		->> 'detail' = 'team_power', 'power out of range';
	assert public.arena_defense_set((select value || '{"defense": []}' from body))
		->> 'detail' = 'defense', 'empty team';
	assert public.arena_me('{"version": 1, "game_version": "0.0.1"}') ->> 'error'
		= 'outdated_version', 'old game';
	begin
		perform count(*) from public.arena_players;
		assert false, 'players are readable';
	exception when insufficient_privilege then null;
	end;
	begin
		perform public.arena_submit_apply('00000000-0000-0000-0000-00000000a002', '{}');
		assert false, 'a player can submit without the function';
	exception when insufficient_privilege then null;
	end;
end $$;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000a003", "role": "authenticated"}';
select public.arena_defense_set((select value from body));

do $$
begin
	-- A C1 v6 defense with its Storyteller bonus (#600); player 2 keeps a v5 one.
	assert public.arena_defense_set((select value
		|| '{"c1_version": 6, "storyteller": {"main": {"atk": 70}}}' from body))
		->> 'status' = 'ok', 'bonus';
	assert public.arena_defense_set((select value || '{"storyteller": {"main": {"atk": 1001}}}' from body))
		->> 'detail' = 'storyteller', 'bonus too large';
	assert public.arena_defense_set((select value || '{"storyteller": {"x": 1}}' from body))
		->> 'detail' = 'storyteller', 'unknown key';
end $$;
-- Player 1 attacks.
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000a001", "role": "authenticated"}';
create temp table offer on commit drop as
	select public.arena_opponents((select value from body)) -> 'opponents' as value;
do $$
declare
	v_me jsonb := public.arena_me((select value from body));
	v_first jsonb := (select value -> 0 from offer);
	v_start jsonb;
begin
	assert v_me -> 'rank' = 'null' and (v_me ->> 'rating')::int = 1000
		and (v_me ->> 'fights_left')::int = 5 and not (v_me ->> 'has_defense')::boolean, 'new player';
	assert (select jsonb_array_length(value) from offer) = 2, 'both opponents';
	assert not v_first ? 'seed', 'no seed before the start';
	assert v_first -> 'storyteller' is not null, 'the owner bonus is offered';
	assert (select count(*) from offer, jsonb_array_elements(offer.value) o
		where (o ->> 'c1_version')::int = 6 and o -> 'storyteller' = '{"main": {"atk": 70}}') = 1,
		'the v6 defense is offered with its bonus';
	assert (select count(*) from offer, jsonb_array_elements(offer.value) o
		where (o ->> 'c1_version')::int = 5) = 1, 'an old v5 defense is still served';

	v_start := public.arena_start((select value from body) || jsonb_build_object(
		'fight_id', v_first ->> 'fight_id'));
	assert v_start ->> 'status' = 'ok' and v_start ? 'seed', 'start';
	assert public.arena_start((select value from body) || jsonb_build_object(
		'fight_id', v_first ->> 'fight_id')) = v_start, 'same start again';
	v_me := public.arena_me((select value from body));
	assert (v_me ->> 'rating')::int = 988 and (v_me ->> 'losses')::int = 1
		and (v_me ->> 'fights_left')::int = 4 and (v_me ->> 'rank')::int = 1, 'provisional loss';
	assert public.arena_start((select value from body)
		|| '{"fight_id": "00000000-0000-0000-0000-000000000000"}') ->> 'error' = 'unknown_fight',
		'unknown fight';
end $$;
reset role;

-- The win replaces the provisional loss; a repeat gets the same answer, another result is refused.
do $$
declare
	v_player uuid := '00000000-0000-0000-0000-00000000a001';
	v_body jsonb;
	v_reply jsonb;
begin
	select jsonb_build_object('fight_id', f.fight_id, 'won', true, 'team', b.value -> 'defense',
		'log_digest', repeat('a', 64))
		into v_body from public.arena_fights f, body b
		where f.attacker = v_player and f.started_at is not null;
	v_reply := public.arena_submit_apply(v_player, v_body);
	assert (v_reply ->> 'http')::int = 200, 'submit';
	assert (v_reply #>> '{body,rating}')::int = 1012 and (v_reply #>> '{body,delta}')::int = 12
		and (v_reply #>> '{body,wins}')::int = 1 and (v_reply #>> '{body,losses}')::int = 0
		and (v_reply #>> '{body,reward}')::int = 2, v_reply::text;
	assert (select rating from public.arena_players
		where user_id = (select defender from public.arena_fights
			where fight_id = (v_body ->> 'fight_id')::uuid)) = 994, 'defender loses half';
	assert public.arena_submit_apply(v_player, v_body) = v_reply, 'repeat';
	assert public.arena_submit_apply(v_player, v_body || '{"won": false}') #>> '{body,error}'
		= 'already_submitted', 'changed result';
end $$;

-- The day's limit.
insert into public.arena_fights (attacker, defender, season, defense, c1_version, defender_power,
	started_at, day, response)
select attacker, defender, season, defense, c1_version, defender_power, now(),
	public.score_period('echo', now()), '{}'
from public.arena_fights, generate_series(1, 4)
where started_at is not null;
set local role authenticated;
do $$
declare v_other text;
begin
	assert (public.arena_me((select value from body)) ->> 'fights_left')::int = 0, 'none left';
	select value -> 1 ->> 'fight_id' into v_other from offer;
	assert public.arena_start((select value from body)
		|| jsonb_build_object('fight_id', v_other)) ->> 'error' = 'limit_reached', 'limit';
end $$;
reset role;

-- A season ends: grade and rank are kept, only fighters get them, ratings drop a grade.
update public.arena_players set season = '2000-01';
update public.arena_players set rating = 1350 where user_id = '00000000-0000-0000-0000-00000000a001';
set local role authenticated;
do $$
declare
	v_me jsonb := public.arena_me((select value from body));
	v_board jsonb;
begin
	assert (v_me ->> 'rating')::int = 1100 and (v_me ->> 'wins')::int = 0, 'gold restarts at 1100';
	assert v_me -> 'season_results'
		= '[{"season": "2000-01", "grade": "gold", "rank": 1, "title": true}]', v_me::text;
	perform public.arena_ack_season((select value || '{"season": "2000-01"}' from body));
	assert public.arena_me((select value from body)) -> 'season_results' = '[]', 'acknowledged';
	v_board := public.arena_leaderboard((select value || '{"season": "2000-01"}' from body));
	assert (v_board ->> 'total')::int = 1 and (v_board #>> '{me,rank}')::int = 1, v_board::text;
	assert (public.arena_leaderboard((select value from body)) ->> 'total')::int = 0,
		'nobody has fought yet';
end $$;
rollback;
