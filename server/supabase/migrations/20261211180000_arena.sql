-- E6-40: the Arena (contract C5). Clients have no write right: everything goes through the functions
-- below. A season is closed for everybody at once, by the first call of the next one, so that the
-- final ranks are those of the whole season.

create table public.arena_players (
	user_id uuid primary key references public.players (id) on delete cascade,
	defense jsonb,
	storyteller jsonb not null default '{}',
	c1_version integer,
	defense_power integer,
	rating integer not null check (rating >= 0),
	wins integer not null default 0,
	losses integer not null default 0,
	season text not null,
	updated_at timestamptz not null default now()
);

create index arena_players_ranking_idx
	on public.arena_players (season, rating desc, wins desc, losses, updated_at);
create index arena_players_rating_idx on public.arena_players (rating) where defense is not null;

-- An offer; once started, a fight. It keeps what a later re-simulation needs.
create table public.arena_fights (
	fight_id uuid primary key default gen_random_uuid(),
	attacker uuid not null references public.players (id) on delete cascade,
	defender uuid not null references public.players (id) on delete cascade,
	season text not null,
	defense jsonb not null,
	storyteller jsonb not null default '{}',
	attacker_storyteller jsonb,
	c1_version integer not null,
	defender_power integer not null,
	created_at timestamptz not null default now(),
	started_at timestamptz,
	day text,
	seed bigint,
	attacker_rating integer,
	defender_rating integer,
	attacker_change integer,
	defender_change integer,
	submitted_at timestamptz,
	won boolean,
	team jsonb,
	log_digest text,
	flags text[] not null default '{}',
	response jsonb
);

create index arena_fights_attacker_idx on public.arena_fights (attacker, created_at desc);
create index arena_fights_day_idx on public.arena_fights (attacker, day) where started_at is not null;

create table public.arena_history (
	user_id uuid not null references public.players (id) on delete cascade,
	season text not null,
	grade text not null,
	rating integer not null,
	wins integer not null,
	losses integer not null,
	rank integer not null,
	title boolean not null,
	acked boolean not null default false,
	primary key (user_id, season)
);

create index arena_history_ranking_idx on public.arena_history (season, rank);

alter table public.arena_players enable row level security;
alter table public.arena_fights enable row level security;
alter table public.arena_history enable row level security;
revoke all on public.arena_players, public.arena_fights, public.arena_history from anon, authenticated;

-- `arena_grades`: the thresholds of data/arena_grades.csv (a test keeps both equal); the season
-- rewards stay in the game's data.
insert into public.config (key, value) values
	('arena', '{"start_rating": 1000, "k": 24, "fights_per_day": 5, "fight_minutes": 15,
		"range": 150, "reward_win": 2, "reward_loss": 0, "titles": 10, "power_flag_ratio": 1.5,
		"offer_limit": {"count": 90, "window_seconds": 600}}'),
	('arena_grades', '[
		{"id": "bronze", "min_rating": 0, "reset_rating": 1000},
		{"id": "silver", "min_rating": 1100, "reset_rating": 1000},
		{"id": "gold", "min_rating": 1300, "reset_rating": 1100},
		{"id": "platinum", "min_rating": 1500, "reset_rating": 1300},
		{"id": "diamond", "min_rating": 1700, "reset_rating": 1500},
		{"id": "mythic", "min_rating": 1900, "reset_rating": 1700}]')
on conflict (key) do nothing;

create function public.arena_season(p_at timestamptz) returns text
language sql stable set search_path = '' as $$
	select to_char(p_at at time zone 'Europe/Paris', 'YYYY-MM')
$$;

create function public.arena_setting(p_name text) returns numeric
language sql stable security definer set search_path = '' as $$
	select (value ->> p_name)::numeric from public.config where key = 'arena'
$$;

create function public.arena_grade(p_rating integer) returns jsonb
language sql stable security definer set search_path = '' as $$
	select g from public.config c, jsonb_array_elements(c.value) g
	where c.key = 'arena_grades' and (g ->> 'min_rating')::integer <= p_rating
	order by (g ->> 'min_rating')::integer desc limit 1
$$;

-- A refusal of a PostgREST function, with its HTTP status (C5 §5).
create function public.arena_error(p_http integer, p_error text, p_extra jsonb default '{}')
returns jsonb
language plpgsql set search_path = '' as $$
begin
	perform set_config('response.status', p_http::text, true);
	return jsonb_build_object(
		'status', case when p_http in (400, 409, 426) then 'rejected' else 'error' end,
		'error', p_error) || p_extra;
end
$$;

-- What every call checks; null when the body is accepted.
create function public.arena_check(p_body jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_game text;
	v_min text;
begin
	if auth.uid() is null then
		return public.arena_error(401, 'unauthorized');
	end if;
	if jsonb_typeof(p_body) is distinct from 'object' then
		return public.arena_error(400, 'invalid_payload', '{"detail": "body"}');
	end if;
	if p_body -> 'version' is distinct from '1'::jsonb then
		return public.arena_error(400, 'invalid_payload', '{"detail": "version"}');
	end if;
	v_game := p_body ->> 'game_version';
	if v_game is null or v_game !~ '^\d{1,4}\.\d{1,4}\.\d{1,4}$' then
		return public.arena_error(400, 'invalid_payload', '{"detail": "game_version"}');
	end if;
	select value #>> '{}' into strict v_min from public.config where key = 'min_game_version';
	if string_to_array(v_game, '.')::integer[] < string_to_array(v_min, '.')::integer[] then
		return public.arena_error(426, 'outdated_version');
	end if;
	return null;
end
$$;

-- Closes the seasons that are over. Only a player who fought gets a grade, a rank and a reward.
create function public.arena_rollover() returns void
language plpgsql security definer set search_path = '' as $$
declare
	v_season text := public.arena_season(now());
begin
	if not exists (select 1 from public.arena_players where season < v_season) then
		return;
	end if;
	perform pg_advisory_xact_lock(hashtextextended('arena_season', 0));
	insert into public.arena_history (user_id, season, grade, rating, wins, losses, rank, title)
	select r.user_id, r.season, public.arena_grade(r.rating) ->> 'id', r.rating, r.wins, r.losses,
		r.place, r.place <= public.arena_setting('titles')
	from (select p.*, row_number() over (partition by p.season
			order by p.rating desc, p.wins desc, p.losses, p.updated_at, p.user_id)::integer as place
		from public.arena_players p
		where p.season < v_season and p.wins + p.losses > 0) r
	on conflict (user_id, season) do nothing;
	update public.arena_players set
		rating = (public.arena_grade(rating) ->> 'reset_rating')::integer,
		wins = 0, losses = 0, season = v_season, updated_at = now()
	where season < v_season;
end
$$;

create function public.arena_enter(p_player uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
	insert into public.players (id) values (p_player) on conflict (id) do nothing;
	perform public.arena_rollover();
	insert into public.arena_players (user_id, rating, season)
		values (p_player, public.arena_setting('start_rating'), public.arena_season(now()))
		on conflict (user_id) do nothing;
end
$$;

create function public.arena_fights_left(p_player uuid) returns integer
language sql stable security definer set search_path = '' as $$
	select greatest(public.arena_setting('fights_per_day')::integer - (
		select count(*)::integer from public.arena_fights
		where attacker = p_player and started_at is not null
			and day = public.score_period('echo', now())), 0)
$$;

-- The public ranking, current and past seasons: no defense in it.
create view public.arena_public as
select p.season, row_number() over (partition by p.season
		order by p.rating desc, p.wins desc, p.losses, p.updated_at, p.user_id)::integer as rank,
	p.user_id as player_id, pl.pseudo, pl.avatar, p.rating, p.wins, p.losses, false as title
from public.arena_players p
join public.players pl on pl.id = p.user_id
where p.wins + p.losses > 0
union all
select h.season, h.rank, h.user_id, pl.pseudo, pl.avatar, h.rating, h.wins, h.losses, h.title
from public.arena_history h
join public.players pl on pl.id = h.user_id;

revoke all on public.arena_public from anon, authenticated;
grant select on public.arena_public to anon, authenticated;

create function public.arena_me(jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_me uuid := auth.uid();
	v_error jsonb := public.arena_check($1);
	v_row public.arena_players;
begin
	if v_error is not null then
		return v_error;
	end if;
	perform public.arena_enter(v_me);
	select * into strict v_row from public.arena_players where user_id = v_me;
	return jsonb_build_object(
		'status', 'ok', 'season', v_row.season, 'rating', v_row.rating,
		'wins', v_row.wins, 'losses', v_row.losses,
		'rank', (select rank from public.arena_public
			where season = v_row.season and player_id = v_me),
		'fights_left', public.arena_fights_left(v_me),
		'has_defense', v_row.defense is not null,
		'season_results', coalesce((select jsonb_agg(jsonb_build_object(
				'season', season, 'grade', grade, 'rank', rank, 'title', title) order by season)
			from public.arena_history where user_id = v_me and not acked), '[]'));
end
$$;

create function public.arena_ack_season(jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_error jsonb := public.arena_check($1);
begin
	if v_error is not null then
		return v_error;
	end if;
	if coalesce($1 ->> 'season', '') !~ '^\d{4}-\d{2}$' then
		return public.arena_error(400, 'invalid_payload', '{"detail": "season"}');
	end if;
	update public.arena_history set acked = true
		where user_id = auth.uid() and season = $1 ->> 'season';
	return '{"status": "ok"}';
end
$$;

-- A `teams.player` array of a C1 input: 5 different monsters of the player on 5 different cells.
create function public.arena_team_ok(p_team jsonb) returns boolean
language plpgsql immutable set search_path = '' as $$
declare
	v_unit jsonb;
	v_ids text[] := '{}';
	v_cells text[] := '{}';
begin
	if jsonb_typeof(p_team) is distinct from 'array' then
		return false;
	end if;
	if jsonb_array_length(p_team) <> 5 or length(p_team::text) > 8192 then
		return false;
	end if;
	for v_unit in select * from jsonb_array_elements(p_team) loop
		if jsonb_typeof(v_unit) <> 'object'
			or coalesce(v_unit ->> 'monster_id', '') !~ '^[a-z0-9_]{1,64}$'
			or coalesce(v_unit ->> 'source', 'monsters') <> 'monsters'
			or jsonb_typeof(v_unit -> 'level') is distinct from 'number'
			or jsonb_typeof(v_unit -> 'row') is distinct from 'number'
			or jsonb_typeof(v_unit -> 'col') is distinct from 'number' then
			return false;
		end if;
		if (v_unit ->> 'level')::numeric not between 1 and 1000
			or (v_unit ->> 'row')::numeric not in (0, 1)
			or (v_unit ->> 'col')::numeric not in (0, 1, 2) then
			return false;
		end if;
		v_ids := v_ids || (v_unit ->> 'monster_id');
		v_cells := v_cells || format('%s,%s', (v_unit ->> 'row')::numeric::integer,
			(v_unit ->> 'col')::numeric::integer);
	end loop;
	return (select count(distinct i) from unnest(v_ids) i) = 5
		and (select count(distinct c) from unnest(v_cells) c) = 5;
end
$$;

-- The lowest and highest power the levels of a team allow (the bounds of the scores).
create function public.arena_power_bounds(p_team jsonb, out lowest numeric, out highest numeric)
language sql stable security definer set search_path = '' as $$
	select
		sum((c.value #>> '{unit_power,min_base}')::numeric
			+ (c.value #>> '{unit_power,min_per_level}')::numeric * ((u ->> 'level')::numeric - 1)),
		sum((c.value #>> '{unit_power,max_base}')::numeric
			+ (c.value #>> '{unit_power,max_per_level}')::numeric * ((u ->> 'level')::numeric - 1))
	from public.config c, jsonb_array_elements(p_team) u
	where c.key = 'plausibility'
$$;

-- A Storyteller bonus (C1 v6): its shape only, the server does not recompute it from gear.
create function public.arena_bonus_ok(p_bonus jsonb) returns boolean
language plpgsql immutable set search_path = '' as $$
declare
	v_key text;
	v_value jsonb;
begin
	if p_bonus is null then
		return true;
	end if;
	if jsonb_typeof(p_bonus) <> 'object' or length(p_bonus::text) > 2048 then
		return false;
	end if;
	if exists (select 1 from jsonb_object_keys(p_bonus) k
		where k not in ('main', 'unique', 'milestones')) then
		return false;
	end if;
	if p_bonus ? 'main' then
		if jsonb_typeof(p_bonus -> 'main') <> 'object' then
			return false;
		end if;
		for v_key, v_value in select * from jsonb_each(p_bonus -> 'main') loop
			if v_key not in ('atk', 'hp', 'def', 'spd', 'skill_power')
				or jsonb_typeof(v_value) <> 'number'
				or (v_value #>> '{}') !~ '^\d{1,4}$' or (v_value #>> '{}')::integer > 1000 then
				return false;
			end if;
		end loop;
	end if;
	return coalesce(jsonb_typeof(p_bonus -> 'unique'), 'array') = 'array'
		and coalesce(jsonb_typeof(p_bonus -> 'milestones'), 'array') = 'array';
end
$$;

create function public.arena_defense_set(jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_me uuid := auth.uid();
	v_error jsonb := public.arena_check($1);
	v_power numeric;
	v_bounds record;
begin
	if v_error is not null then
		return v_error;
	end if;
	if not public.arena_team_ok($1 -> 'defense') then
		return public.arena_error(400, 'invalid_payload', '{"detail": "defense"}');
	end if;
	if jsonb_typeof($1 -> 'c1_version') is distinct from 'number'
		or ($1 ->> 'c1_version') !~ '^[1-9]\d?$' then
		return public.arena_error(400, 'invalid_payload', '{"detail": "c1_version"}');
	end if;
	if jsonb_typeof($1 -> 'team_power') is distinct from 'number' then
		return public.arena_error(400, 'invalid_payload', '{"detail": "team_power"}');
	end if;
	v_power := ($1 ->> 'team_power')::numeric;
	select * into v_bounds from public.arena_power_bounds($1 -> 'defense');
	if v_power not between v_bounds.lowest and v_bounds.highest then
		return public.arena_error(400, 'invalid_payload', '{"detail": "team_power"}');
	end if;
	if not public.arena_bonus_ok($1 -> 'storyteller') then
		return public.arena_error(400, 'invalid_payload', '{"detail": "storyteller"}');
	end if;
	perform public.arena_enter(v_me);
	update public.arena_players set defense = $1 -> 'defense',
		storyteller = coalesce($1 -> 'storyteller', '{}'),
		c1_version = ($1 ->> 'c1_version')::integer, defense_power = v_power::integer
		where user_id = v_me;
	return '{"status": "ok"}';
end
$$;

create function public.arena_opponents(jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_me uuid := auth.uid();
	v_error jsonb := public.arena_check($1);
	v_limit jsonb;
	v_window interval;
	v_count integer;
	v_oldest timestamptz;
	v_rating integer;
	v_recent uuid[];
	v_range integer;
	v_offers jsonb;
begin
	if v_error is not null then
		return v_error;
	end if;
	perform pg_advisory_xact_lock(hashtextextended(v_me::text, 0));
	perform public.arena_enter(v_me);

	select value -> 'offer_limit' into strict v_limit from public.config where key = 'arena';
	v_window := make_interval(secs => (v_limit ->> 'window_seconds')::integer);
	select count(*), min(created_at) into v_count, v_oldest from public.arena_fights
		where attacker = v_me and created_at > now() - v_window;
	if v_count >= (v_limit ->> 'count')::integer then
		return public.arena_error(429, 'rate_limited', jsonb_build_object('retry_after',
			greatest(ceil(extract(epoch from v_oldest + v_window - now()))::integer, 1)));
	end if;
	delete from public.arena_fights where attacker = v_me and started_at is null
		and created_at < now() - make_interval(mins => public.arena_setting('fight_minutes')::integer);

	select rating into strict v_rating from public.arena_players where user_id = v_me;
	select coalesce(array_agg(defender), '{}') into v_recent from (
		select defender from public.arena_fights
		where attacker = v_me and started_at is not null
		order by started_at desc limit 3) r;
	-- With too few players to avoid the last three, they come back.
	if not exists (select 1 from public.arena_players
		where defense is not null and user_id <> v_me and user_id <> all (v_recent)) then
		v_recent := '{}';
	end if;
	-- The usual range, widened to the closest rating when it holds nobody.
	select greatest(public.arena_setting('range')::integer, min(abs(rating - v_rating)))
		into v_range from public.arena_players
		where defense is not null and user_id <> v_me and user_id <> all (v_recent);

	with picked as (
		select * from public.arena_players
		where defense is not null and user_id <> v_me and user_id <> all (v_recent)
			and abs(rating - v_rating) <= v_range
		order by random() limit 3
	), offered as (
		insert into public.arena_fights
			(attacker, defender, season, defense, storyteller, c1_version, defender_power)
		select v_me, user_id, season, defense, storyteller, c1_version, defense_power from picked
		returning fight_id, defender
	)
	select coalesce(jsonb_agg(jsonb_build_object(
			'fight_id', o.fight_id, 'pseudo', pl.pseudo, 'avatar', pl.avatar, 'rating', p.rating,
			'team_power', p.defense_power, 'defense', p.defense, 'storyteller', p.storyteller,
			'c1_version', p.c1_version)), '[]')
		into v_offers
	from offered o
	join picked p on p.user_id = o.defender
	join public.players pl on pl.id = o.defender;

	return jsonb_build_object('status', 'ok', 'opponents', v_offers);
end
$$;

-- The rating change of the attacker for a result (Elo); the defender gets half the opposite.
create function public.arena_delta(p_attacker integer, p_defender integer, p_won boolean)
returns integer
language sql stable security definer set search_path = '' as $$
	select round(public.arena_setting('k') * (p_won::integer
		- 1.0 / (1.0 + power(10.0, (p_defender - p_attacker) / 400.0))))::integer
$$;

-- Counts a fight and records it as lost until `arena_submit` says otherwise.
create function public.arena_start(jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_me uuid := auth.uid();
	v_error jsonb := public.arena_check($1);
	v_id text := $1 ->> 'fight_id';
	v_fight public.arena_fights;
	v_life interval;
	v_attacker integer;
	v_defender integer;
	v_delta integer;
	v_change integer;
	v_other integer;
begin
	if v_error is not null then
		return v_error;
	end if;
	if v_id is null or v_id !~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then
		return public.arena_error(400, 'invalid_payload', '{"detail": "fight_id"}');
	end if;
	perform pg_advisory_xact_lock(hashtextextended(v_me::text, 0));
	perform public.arena_enter(v_me);
	select * into v_fight from public.arena_fights
		where fight_id = v_id::uuid and attacker = v_me;
	if not found then
		return public.arena_error(404, 'unknown_fight');
	end if;
	v_life := make_interval(mins => public.arena_setting('fight_minutes')::integer);
	if v_fight.season <> public.arena_season(now())
		or now() > coalesce(v_fight.started_at, v_fight.created_at) + v_life then
		return public.arena_error(409, 'fight_expired');
	end if;

	-- A start whose answer was lost gets the same fight again, counted once.
	if v_fight.started_at is not null then
		if v_fight.response is not null then
			return public.arena_error(409, 'already_submitted');
		end if;
		return jsonb_build_object('status', 'ok', 'seed', v_fight.seed, 'defense', v_fight.defense,
			'storyteller', v_fight.storyteller);
	end if;
	if public.arena_fights_left(v_me) = 0 then
		return public.arena_error(409, 'limit_reached');
	end if;

	-- Both rows, always locked in the same order.
	perform 1 from public.arena_players where user_id in (v_me, v_fight.defender)
		order by user_id for update;
	select rating into strict v_attacker from public.arena_players where user_id = v_me;
	select rating into strict v_defender
		from public.arena_players where user_id = v_fight.defender;
	v_delta := public.arena_delta(v_attacker, v_defender, false);
	v_change := greatest(v_delta, -v_attacker);
	v_other := greatest(round(-v_delta / 2.0)::integer, -v_defender);
	update public.arena_players
		set rating = rating + v_change, losses = losses + 1, updated_at = now()
		where user_id = v_me;
	update public.arena_players set rating = rating + v_other, updated_at = now()
		where user_id = v_fight.defender;
	update public.arena_fights set
		started_at = now(), day = public.score_period('echo', now()),
		seed = floor(random() * 2147483647)::bigint,
		attacker_rating = v_attacker, defender_rating = v_defender,
		attacker_change = v_change, defender_change = v_other
		where fight_id = v_fight.fight_id
		returning * into v_fight;
	return jsonb_build_object('status', 'ok', 'seed', v_fight.seed, 'defense', v_fight.defense,
			'storyteller', v_fight.storyteller);
end
$$;

-- Stores a result the Edge Function has checked. Returns {http, body}.
create function public.arena_submit_apply(p_player uuid, p_body jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_fight public.arena_fights;
	v_won boolean := (p_body ->> 'won')::boolean;
	v_team jsonb := p_body -> 'team';
	v_bonus jsonb := p_body -> 'storyteller';
	v_delta integer;
	v_applied integer;
	v_flags text[] := '{}';
	v_response jsonb;
	v_row public.arena_players;
begin
	perform pg_advisory_xact_lock(hashtextextended(p_player::text, 0));
	perform public.arena_rollover();
	select * into v_fight from public.arena_fights
		where fight_id = (p_body ->> 'fight_id')::uuid and attacker = p_player
			and started_at is not null;
	if not found then
		return '{"http": 404, "body": {"status": "error", "error": "unknown_fight"}}';
	end if;
	if v_fight.response is not null then
		if v_fight.won = v_won and v_fight.team = v_team
			and v_fight.log_digest = p_body ->> 'log_digest' then
			return jsonb_build_object('http', 200, 'body', v_fight.response);
		end if;
		return '{"http": 409, "body": {"status": "rejected", "error": "already_submitted"}}';
	end if;
	if v_fight.season <> public.arena_season(now()) or now() > v_fight.started_at
		+ make_interval(mins => public.arena_setting('fight_minutes')::integer) then
		return '{"http": 409, "body": {"status": "rejected", "error": "fight_expired"}}';
	end if;

	if not public.arena_bonus_ok(v_bonus) then
		return '{"http": 400, "body": {"status": "rejected", "error": "invalid_payload", "detail": "storyteller"}}';
	end if;

	-- Anti-cheat, V1: written down, nothing is refused.
	if exists (select 1 from public.config c, jsonb_array_elements(v_team) u
		where c.key = 'plausibility'
			and (u ->> 'level')::numeric > (c.value ->> 'level_max')::numeric) then
		v_flags := v_flags || 'level_above_max'::text;
	end if;
	if v_won and v_fight.defender_power > (select highest from public.arena_power_bounds(v_team))
		* public.arena_setting('power_flag_ratio') then
		v_flags := v_flags || 'impossible_win'::text;
	end if;

	if v_won then
		perform 1 from public.arena_players where user_id in (p_player, v_fight.defender)
			order by user_id for update;
		-- The provisional loss is taken back, then the win applied.
		v_delta := public.arena_delta(v_fight.attacker_rating, v_fight.defender_rating, true);
		update public.arena_players set
			rating = greatest(rating - v_fight.attacker_change + v_delta, 0),
			wins = wins + 1, losses = greatest(losses - 1, 0), updated_at = now()
			where user_id = p_player;
		update public.arena_players set
			rating = greatest(rating - v_fight.defender_change
				+ round(-v_delta / 2.0)::integer, 0), updated_at = now()
			where user_id = v_fight.defender;
		v_applied := v_delta;
	else
		v_applied := v_fight.attacker_change;
	end if;

	select * into strict v_row from public.arena_players where user_id = p_player;
	v_response := jsonb_build_object('status', 'ok', 'rating', v_row.rating, 'delta', v_applied,
		'wins', v_row.wins, 'losses', v_row.losses,
		'fights_left', public.arena_fights_left(p_player),
		'reward', public.arena_setting(case when v_won then 'reward_win' else 'reward_loss' end));
	update public.arena_fights set submitted_at = now(), won = v_won, team = v_team,
		attacker_storyteller = coalesce(v_bonus, '{}'), log_digest = p_body ->> 'log_digest', flags = v_flags, response = v_response
		where fight_id = v_fight.fight_id;
	return jsonb_build_object('http', 200, 'body', v_response);
end
$$;

create function public.arena_leaderboard(jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_me uuid := auth.uid();
	v_error jsonb := public.arena_check($1);
	v_season text;
begin
	if v_error is not null then
		return v_error;
	end if;
	perform public.arena_rollover();
	v_season := coalesce($1 ->> 'season', public.arena_season(now()));
	return jsonb_build_object(
		'status', 'ok', 'season', v_season,
		'rows', coalesce((select jsonb_agg(to_jsonb(a) - 'season' order by a.rank)
			from public.arena_public a where a.season = v_season and a.rank <= 100), '[]'),
		'me', (select to_jsonb(a) - 'season' from public.arena_public a
			where a.season = v_season and a.player_id = v_me),
		'total', (select count(*) from public.arena_public where season = v_season));
end
$$;

-- Only the calls of C5 are open to players; `arena_submit_apply` to the Edge Function.
revoke execute on function
	public.arena_season(timestamptz), public.arena_setting(text), public.arena_grade(integer),
	public.arena_error(integer, text, jsonb), public.arena_check(jsonb), public.arena_rollover(),
	public.arena_enter(uuid), public.arena_fights_left(uuid), public.arena_team_ok(jsonb),
	public.arena_power_bounds(jsonb), public.arena_bonus_ok(jsonb), public.arena_delta(integer, integer, boolean),
	public.arena_submit_apply(uuid, jsonb), public.arena_me(jsonb), public.arena_ack_season(jsonb),
	public.arena_defense_set(jsonb), public.arena_opponents(jsonb), public.arena_start(jsonb),
	public.arena_leaderboard(jsonb)
	from public, anon, authenticated;
grant execute on function
	public.arena_me(jsonb), public.arena_ack_season(jsonb), public.arena_defense_set(jsonb),
	public.arena_opponents(jsonb), public.arena_start(jsonb), public.arena_leaderboard(jsonb)
	to authenticated;
grant execute on function public.arena_submit_apply(uuid, jsonb) to service_role;
