-- E6-2: scores and leaderboards (contract C4). Only the submit_score Edge Function writes.

create table public.config (
	key text primary key,
	value jsonb not null
);

alter table public.config enable row level security;
revoke all on public.config from anon, authenticated;
grant select on public.config to anon, authenticated;
create policy "config_select_public" on public.config
	for select to anon, authenticated
	using (true);

-- `plausibility`: wide bounds around what the game's data allows, so that no real fight is refused.
insert into public.config (key, value) values
	('min_game_version', '"0.1.0"'),
	('submit_grace_minutes', '10'),
	('submit_rate_limit', '{"count": 30, "window_seconds": 600}'),
	('plausibility', '{
		"level_max": 60,
		"unit_power": {"min_base": 700, "min_per_level": 25, "max_base": 1700, "max_per_level": 80},
		"damage_per_power": 60,
		"well_floor_max": 50,
		"attempts_max": {"echo": 3, "titan_free": 27, "titan_balanced": 27}
	}');

-- One row per player, mode and period: their best score.
create table public.scores (
	player_id uuid not null references public.players (id) on delete cascade,
	mode text not null check (mode in ('well', 'echo', 'titan_free', 'titan_balanced')),
	period text not null,
	score bigint not null check (score >= 0),
	team jsonb not null,
	team_power integer not null check (team_power >= 0),
	attempts integer not null check (attempts >= 1),
	game_version text not null,
	seed bigint not null,
	submission_id uuid not null unique,
	created_at timestamptz not null default now(),
	primary key (player_id, mode, period)
);

create index scores_ranking_idx
	on public.scores (mode, period, score desc, team_power, attempts, created_at);

-- Every submission received: the rate limit counts them, and an accepted one keeps its answer.
create table public.submissions (
	id bigint generated always as identity primary key,
	player_id uuid not null references public.players (id) on delete cascade,
	submission_id uuid not null,
	received_at timestamptz not null default now(),
	response jsonb
);

create index submissions_player_idx on public.submissions (player_id, received_at);
create unique index submissions_accepted_idx
	on public.submissions (submission_id) where response is not null;

alter table public.scores enable row level security;
alter table public.submissions enable row level security;
revoke all on public.scores, public.submissions from anon, authenticated;

-- The period of an instant: game days and weeks start at 04:00 Europe/Paris (C4 §1).
create function public.score_period(p_mode text, p_at timestamptz) returns text
language sql stable set search_path = '' as $$
	select case p_mode
		when 'well' then 'all'
		when 'echo' then to_char((p_at at time zone 'Europe/Paris') - interval '4 hours', 'YYYY-MM-DD')
		else to_char((p_at at time zone 'Europe/Paris') - interval '4 hours', 'IYYY-"W"IW')
	end
$$;

-- The reset that ends a period; null for the endless Well and for a period that does not exist.
create function public.score_period_end(p_mode text, p_period text) returns timestamptz
language plpgsql stable set search_path = '' as $$
declare
	v_format text := case p_mode when 'echo' then 'YYYY-MM-DD' else 'IYYY-"W"IW' end;
	v_first date;
begin
	if p_mode = 'well' then
		return null;
	end if;
	v_first := to_date(p_period, v_format);
	if to_char(v_first, v_format) <> p_period then
		return null;
	end if;
	return ((v_first + case p_mode when 'echo' then 1 else 7 end) + time '04:00')
		at time zone 'Europe/Paris';
exception when datetime_field_overflow or invalid_datetime_format then
	return null;
end
$$;

-- No late submission can reach a closed period: only then are its teams published.
create function public.score_period_closed(p_mode text, p_period text) returns boolean
language sql stable security definer set search_path = '' as $$
	select coalesce(now() > public.score_period_end(p_mode, p_period) + make_interval(mins =>
		(select (value #>> '{}')::integer from public.config where key = 'submit_grace_minutes')),
		false)
$$;

-- Runs with its owner's rights: the only way to read `scores`.
create view public.leaderboard as
select
	row_number() over (partition by s.mode, s.period
		order by s.score desc, s.team_power, s.attempts, s.created_at, s.player_id)::integer as rank,
	s.mode, s.period, s.player_id, p.pseudo, s.score, s.team_power, s.attempts,
	case when public.score_period_closed(s.mode, s.period) then s.team end as team
from public.scores s
join public.players p on p.id = s.player_id;

revoke all on public.leaderboard from anon, authenticated;
grant select on public.leaderboard to anon, authenticated;

create function public.my_rank(p_mode text, p_period text) returns jsonb
language sql stable security definer set search_path = '' as $$
	select to_jsonb(l) - 'mode' - 'period' || jsonb_build_object(
		'team', s.team,
		'total', (select count(*) from public.scores
			where mode = p_mode and period = p_period))
	from public.leaderboard l
	join public.scores s using (player_id, mode, period)
	where l.mode = p_mode and l.period = p_period and l.player_id = auth.uid()
$$;

-- Stores a submission the Edge Function has checked. `p_rejection` is its refusal ({http, body}),
-- if any: it still counts for the rate limit. Returns {http, body} (C4 §5).
create function public.submit_score_apply(p_player uuid, p_submission jsonb, p_rejection jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_id uuid := (p_submission ->> 'submission_id')::uuid;
	v_mode text := p_submission ->> 'mode';
	v_period text := p_submission ->> 'period';
	v_score bigint := (p_submission ->> 'score')::bigint;
	v_power integer := (p_submission ->> 'team_power')::integer;
	v_attempts integer := (p_submission ->> 'attempts')::integer;
	v_limit jsonb;
	v_window interval;
	v_oldest timestamptz;
	v_count integer;
	v_log bigint;
	v_end timestamptz;
	v_grace integer;
	v_best boolean;
	v_response jsonb;
	v_owner uuid;
begin
	-- One submission of a player at a time.
	perform pg_advisory_xact_lock(hashtextextended(p_player::text, 0));

	select player_id, response into v_owner, v_response from public.submissions
		where submission_id = v_id and response is not null;
	if found then
		if v_owner = p_player then
			return jsonb_build_object('http', 200, 'body', v_response);
		end if;
		return jsonb_build_object('http', 400, 'body', jsonb_build_object(
			'status', 'rejected', 'error', 'invalid_payload', 'detail', 'submission_id'));
	end if;

	-- An account whose profile request never arrived.
	insert into public.players (id) values (p_player) on conflict (id) do nothing;

	select value into strict v_limit from public.config where key = 'submit_rate_limit';
	v_window := make_interval(secs => (v_limit ->> 'window_seconds')::integer);
	delete from public.submissions
		where player_id = p_player and response is null and received_at <= now() - v_window;
	select count(*), min(received_at) into v_count, v_oldest from public.submissions
		where player_id = p_player and received_at > now() - v_window;
	if v_count >= (v_limit ->> 'count')::integer then
		return jsonb_build_object('http', 429, 'body', jsonb_build_object(
			'status', 'error', 'error', 'rate_limited', 'retry_after',
			greatest(ceil(extract(epoch from v_oldest + v_window - now()))::integer, 1)));
	end if;
	insert into public.submissions (player_id, submission_id) values (p_player, v_id)
		returning id into v_log;

	if p_rejection is not null then
		return p_rejection;
	end if;

	if v_period is distinct from public.score_period(v_mode, now()) then
		v_end := public.score_period_end(v_mode, v_period);
		if v_end is null or v_end > now() then
			return jsonb_build_object('http', 400, 'body', jsonb_build_object(
				'status', 'rejected', 'error', 'invalid_payload', 'detail', 'period'));
		end if;
		select (value #>> '{}')::integer into strict v_grace
			from public.config where key = 'submit_grace_minutes';
		if now() > v_end + make_interval(mins => v_grace) then
			return jsonb_build_object('http', 409, 'body', jsonb_build_object(
				'status', 'rejected', 'error', 'period_closed'));
		end if;
	end if;

	insert into public.scores as s (player_id, mode, period, score, team, team_power, attempts,
		game_version, seed, submission_id)
	values (p_player, v_mode, v_period, v_score, p_submission -> 'team', v_power, v_attempts,
		p_submission ->> 'game_version', (p_submission ->> 'seed')::bigint, v_id)
	on conflict (player_id, mode, period) do update set
		score = excluded.score, team = excluded.team, team_power = excluded.team_power,
		attempts = excluded.attempts, game_version = excluded.game_version,
		seed = excluded.seed, submission_id = excluded.submission_id, created_at = now()
	where (excluded.score, -excluded.team_power, -excluded.attempts)
		> (s.score, -s.team_power, -s.attempts);
	v_best := found;

	v_response := jsonb_build_object('status', 'accepted', 'best', v_best, 'rank',
		(select rank from public.leaderboard
			where mode = v_mode and period = v_period and player_id = p_player));
	update public.submissions set response = v_response where id = v_log;
	return jsonb_build_object('http', 200, 'body', v_response);
end
$$;

revoke execute on function public.submit_score_apply(uuid, jsonb, jsonb)
	from public, anon, authenticated;
grant execute on function public.submit_score_apply(uuid, jsonb, jsonb) to service_role;
revoke execute on function public.my_rank(text, text) from public, anon;
grant execute on function public.my_rank(text, text) to authenticated;
