-- E14-2: the fixes of docs/PERF_DB.md that change no result and no rule.
-- 1. score_rank: the rank of one player as a count through the ranking index, used by my_rank and by
--    submit_score_apply (was: the whole leaderboard view filtered after its window). 2. The leaderboard view asks
--    whether a period is closed once per period, not once per row. 3. The weekly job deletes answered
--    submissions after 14 days. NOT here: a `leaderboard_top` function (the top 100 in 1.7 ms instead of 18)
--    would change the client call of contract C4 §6; and the purge of Titan scores, which waits for a human
--    decision on how long a claim stays possible. See docs/PERF_DB.md.

-- Whether a period is over is the same for all its rows: asked once per (mode, period).
create or replace view public.leaderboard as
select
	row_number() over (partition by s.mode, s.period
		order by s.score desc, s.team_power, s.attempts, s.created_at, s.player_id)::integer as rank,
	s.mode, s.period, s.player_id, p.pseudo, s.score, s.team_power, s.attempts,
	case when c.closed then s.team end as team
from public.scores s
join public.players p on p.id = s.player_id
join (select mode, period, public.score_period_closed(mode, period) as closed
	from public.scores group by mode, period) c on c.mode = s.mode and c.period = s.period;

-- 1 + the number of scores ahead of the player's, in the order of the ranking; null without a score.
create function public.score_rank(p_mode text, p_period text, p_player uuid) returns integer
language sql stable security definer set search_path = '' as $$
	select (1 + (select count(*) from public.scores o
		where o.mode = me.mode and o.period = me.period
			and (o.score > me.score or (o.score = me.score and (o.team_power, o.attempts, o.created_at,
				o.player_id) < (me.team_power, me.attempts, me.created_at, me.player_id)))))::integer
	from public.scores me
	where me.mode = p_mode and me.period = p_period and me.player_id = p_player
$$;

revoke execute on function public.score_rank(text, text, uuid) from public, anon, authenticated;
grant execute on function public.score_rank(text, text, uuid) to service_role;

create or replace function public.my_rank(p_mode text, p_period text) returns jsonb
language sql stable security definer set search_path = '' as $$
	select jsonb_build_object(
		'rank', public.score_rank(p_mode, p_period, s.player_id),
		'player_id', s.player_id, 'pseudo', p.pseudo, 'score', s.score, 'team_power', s.team_power,
		'attempts', s.attempts, 'team', s.team,
		'total', (select count(*) from public.scores where mode = p_mode and period = p_period))
	from public.scores s
	join public.players p on p.id = s.player_id
	where s.mode = p_mode and s.period = p_period and s.player_id = auth.uid()
$$;

-- Same function, the rank of the answer by `score_rank`.
create or replace function public.submit_score_apply(p_player uuid, p_submission jsonb, p_rejection jsonb)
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
		public.score_rank(v_mode, v_period, p_player));
	update public.submissions set response = v_response where id = v_log;
	return jsonb_build_object('http', 200, 'body', v_response);
end
$$;

insert into public.config (key, value) values ('submission_keep_days', '14')
on conflict (key) do nothing;

-- Same function, plus the purge of answered submissions.
create or replace function public.weekly_maintenance(p_at timestamptz default now()) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	-- The game day: it starts at 04:00 Europe/Paris.
	v_day date := ((p_at at time zone 'Europe/Paris') - interval '4 hours')::date;
	v_launch date;
	v_rule jsonb;
	v_weeks integer;
	v_active integer;
	v_keep integer;
	v_rank integer;
	v_purged integer;
	v_submissions integer;
	v_submission_keep integer;
begin
	select (value #>> '{}')::date into v_launch from public.config where key = 'launch_date';
	if v_launch is not null then
		select value into strict v_rule from public.config where key = 'level_cap_rule';
		-- Weekly resets since the launch (Mondays).
		v_weeks := greatest((date_trunc('week', v_day::timestamp)::date
			- date_trunc('week', v_launch::timestamp)::date) / 7, 0);
		update public.config set value = to_jsonb(least(
				(v_rule ->> 'start')::integer + (v_rule ->> 'weekly_step')::integer * v_weeks,
				(v_rule ->> 'max')::integer))
			where key = 'level_cap';
	end if;

	-- The reference rank: the median of the active players, kept while there is none.
	select (value #>> '{}')::integer into strict v_active
		from public.config where key = 'active_player_days';
	select round(percentile_cont(0.5) within group (order by storyteller_rank))::integer
		into v_rank from public.players
		where storyteller_rank is not null and seen_at > p_at - make_interval(days => v_active);
	if v_rank is not null then
		update public.config set value = to_jsonb(v_rank) where key = 'reference_rank';
	end if;

	select (value #>> '{}')::integer into strict v_keep
		from public.config where key = 'daily_score_keep_days';
	delete from public.scores
		where mode = 'echo' and period < to_char(v_day - v_keep, 'YYYY-MM-DD');
	get diagnostics v_purged = row_count;

	-- An answered submission only serves a retry of the same one, minutes later.
	select (value #>> '{}')::integer into strict v_submission_keep
		from public.config where key = 'submission_keep_days';
	delete from public.submissions
		where response is not null and received_at < p_at - make_interval(days => v_submission_keep);
	get diagnostics v_submissions = row_count;

	return jsonb_build_object(
		'week', public.score_period('titan_free', p_at),
		'level_cap', (select value from public.config where key = 'level_cap'),
		'reference_rank', (select value from public.config where key = 'reference_rank'),
		'purged_scores', v_purged,
		'purged_submissions', v_submissions);
end
$$;
