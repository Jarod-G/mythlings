-- Checks of the E14-2 queries (score_rank, my_rank, the view, the purge) against the ranking they replace, in one transaction that is rolled back.
-- The reference is the window of the old view, written out here. See server/README.md.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) select ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid
	from generate_series(1, 300) i;
insert into public.players (id, pseudo)
	select ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid, 'Joueur' || i
	from generate_series(1, 300) i;
-- Many equal scores, powers and attempts: every tie-break is used.
insert into public.scores (player_id, mode, period, score, team, team_power, attempts, game_version, seed,
		submission_id, created_at)
	select ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid, p.mode, p.period,
		(i % 7) * 100, '[{"monster_id":"ember_fox"}]'::jsonb, 1000 + (i % 3) * 10, 1 + (i % 2), '0.1.0', i,
		gen_random_uuid(), now() - make_interval(mins => i % 5)
	from generate_series(1, 300) i
	cross join (values ('well', 'all'), ('echo', '2026-01-01'),
		('titan_free', public.score_period('titan_free', now()))) p(mode, period);

create temp table reference as
select row_number() over (partition by mode, period
	order by score desc, team_power, attempts, created_at, player_id)::integer as rank,
	mode, period, player_id, score, team_power, attempts
from public.scores;

do $$
declare v_bad integer; v_row record; v_mine jsonb; v_closed boolean; v_total integer;
begin
	-- score_rank = the reference rank, for every score, and null without one.
	select count(*) into v_bad from reference r
		where public.score_rank(r.mode, r.period, r.player_id) is distinct from r.rank;
	assert v_bad = 0, 'score_rank differs from the window rank on ' || v_bad || ' rows';
	assert public.score_rank('well', 'all', '00000000-0000-4000-8000-0000000009ff') is null, 'no score, no rank';

	-- The view still agrees with the reference rank, period by period.
	for v_row in select distinct mode, period from reference loop
		select count(*) into v_bad from public.leaderboard l join reference r using (mode, period, player_id)
			where l.mode = v_row.mode and l.period = v_row.period and l.rank <> r.rank;
		assert v_bad = 0, 'the view differs on ' || v_row.mode;
		assert (select count(*) from public.leaderboard where mode = v_row.mode and period = v_row.period) = 300, 'rows';
	end loop;

	-- The team shows only once the period is over: the closed period (2026-01-01) shows it, the others do not.
	assert (select bool_and(team is not null) from public.leaderboard where mode = 'echo'), 'closed shows teams';
	assert (select bool_and(team is null) from public.leaderboard where mode = 'well'), 'open hides teams';

	-- my_rank: the same answer as the view, key for key.
	for v_row in select * from reference where rank in (1, 2, 57, 150, 300) and mode = 'well' loop
		perform set_config('request.jwt.claims', json_build_object('sub', v_row.player_id, 'role', 'authenticated')::text, true);
		v_mine := public.my_rank('well', 'all');
		assert (v_mine ->> 'rank')::integer = v_row.rank, 'my_rank rank ' || v_row.rank;
		assert (v_mine ->> 'total')::integer = 300, 'total';
		assert (v_mine ->> 'score')::bigint = v_row.score, 'score';
		assert v_mine ? 'team' and v_mine ? 'pseudo' and v_mine ? 'attempts' and v_mine ? 'team_power'
			and v_mine ? 'player_id' and not v_mine ? 'mode' and not v_mine ? 'period', 'keys';
		assert v_mine -> 'team' is not null and jsonb_typeof(v_mine -> 'team') = 'array', 'own team always shown';
	end loop;
	perform set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-0000000009ff","role":"authenticated"}', true);
	assert public.my_rank('well', 'all') is null, 'no score: null';
end $$;

-- The rank in a submission answer is the new one.
do $$
declare v_player uuid := '00000000-0000-4000-8000-000000000001'; v_answer jsonb;
begin
	v_answer := public.submit_score_apply(v_player, jsonb_build_object('submission_id', gen_random_uuid(),
		'mode', 'well', 'period', 'all', 'score', 99999, 'team', '[{"monster_id":"ember_fox"}]'::jsonb,
		'team_power', 5000, 'attempts', 1, 'game_version', '0.1.0', 'seed', 1), null);
	assert v_answer #>> '{body,status}' = 'accepted', v_answer::text;
	assert (v_answer #>> '{body,rank}')::integer = 1, 'best score of all: rank 1';
end $$;

-- The weekly job drops answered submissions after the configured days, and only those.
insert into public.submissions (player_id, submission_id, received_at, response) values
	('00000000-0000-4000-8000-000000000002', gen_random_uuid(), now() - interval '20 days', '{"status":"accepted"}'),
	('00000000-0000-4000-8000-000000000002', gen_random_uuid(), now() - interval '2 days', '{"status":"accepted"}'),
	('00000000-0000-4000-8000-000000000002', gen_random_uuid(), now() - interval '20 days', null);
do $$
declare v_result jsonb;
begin
	v_result := public.weekly_maintenance();
	assert (v_result ->> 'purged_submissions')::integer = 1, v_result::text;
	assert public.weekly_maintenance() ->> 'purged_submissions' = '0', 'second run';
end $$;

rollback;
\echo 'perf: OK'
