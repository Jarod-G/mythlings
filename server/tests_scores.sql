-- Checks of scores, leaderboard and submit_score_apply, in one transaction that is rolled back.
-- See server/README.md.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values
	('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');
insert into public.players (id) values ('00000000-0000-0000-0000-00000000000a');

create function pg_temp.send(p_player text, p_id int, p_changes jsonb default '{}',
	p_rejection jsonb default null) returns jsonb language sql as $$
	select public.submit_score_apply(
		('00000000-0000-0000-0000-00000000000' || p_player)::uuid,
		jsonb_build_object(
			'submission_id', '00000000-0000-4000-8000-' || lpad(p_id::text, 12, '0'),
			'mode', 'titan_free', 'period', public.score_period('titan_free', now()),
			'score', 1000, 'team', '[]'::jsonb, 'team_power', 5000, 'attempts', 2,
			'game_version', '0.1.0', 'seed', 1) || p_changes,
		p_rejection)
$$;

do $$
declare r jsonb; w text := public.score_period('titan_free', now());
begin
	assert public.score_period('echo', '2026-11-28 02:59:00+00') = '2026-11-27', 'before the reset';
	assert public.score_period('echo', '2026-11-28 03:00:00+00') = '2026-11-28', 'winter reset';
	assert public.score_period('titan_free', '2026-07-06 01:59:00+00') = '2026-W27', 'summer';
	assert public.score_period_end('echo', '2026-11-28') = '2026-11-29 03:00:00+00', 'day end';
	assert public.score_period_end('titan_free', '2026-W48') = '2026-11-30 03:00:00+00', 'week end';
	assert public.score_period_end('titan_free', '2026-W60') is null, 'no such week';
	assert public.score_period_end('echo', '2026-02-30') is null, 'no such day';

	r := pg_temp.send('a', 1);
	assert r = '{"http": 200, "body": {"status": "accepted", "best": true, "rank": 1}}', r::text;
	assert pg_temp.send('a', 1, '{"score": 9}') = r, 'a repeated id returns the first answer';
	assert pg_temp.send('b', 1) ->> 'http' = '400', 'an id belongs to its player';
	r := pg_temp.send('a', 2, '{"score": 900}');
	assert r #>> '{body,best}' = 'false', 'a lower score is not the best';
	r := pg_temp.send('a', 3, '{"team_power": 4000}');
	assert r #>> '{body,best}' = 'true', 'same score with less power is better';
	-- b has no profile yet: it is created.
	r := pg_temp.send('b', 4, '{"team_power": 3000}');
	assert r #>> '{body,rank}' = '1', 'lowest power wins a tie';
	assert (select count(*) from public.scores) = 2, 'one row per player';

	r := pg_temp.send('a', 5, '{"score": 99999}', '{"http": 422, "body": {}}');
	assert r ->> 'http' = '422', 'a refusal is passed on';
	assert (select max(score) from public.scores) = 1000, 'and stores nothing';

	assert pg_temp.send('a', 6, '{"period": "2020-W01"}') ->> 'http' = '409', 'closed';
	assert pg_temp.send('a', 7, '{"period": "2099-W01"}') ->> 'http' = '400', 'future';
	assert pg_temp.send('a', 8, '{"period": "2026-W60"}') ->> 'http' = '400', 'no such week';
	assert pg_temp.send('a', 9, '{"mode": "well", "period": "all", "score": 4}') ->> 'http' = '200';

	insert into public.scores values ('00000000-0000-0000-0000-00000000000a', 'echo',
		'2020-01-01', 5, '[1]', 1, 1, '0.1.0', 1, gen_random_uuid());
	assert (select team from public.leaderboard where period = '2020-01-01') = '[1]',
		'a closed period shows its teams';
	assert (select bool_and(team is null) from public.leaderboard where period in (w, 'all')),
		'an open one hides them';

	update public.config set value = '{"count": 3, "window_seconds": 600}'
		where key = 'submit_rate_limit';
	r := pg_temp.send('b', 10);
	r := pg_temp.send('b', 11);
	r := pg_temp.send('b', 12);
	assert r ->> 'http' = '429' and (r #>> '{body,retry_after}')::int between 1 and 600, r::text;
end $$;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
do $$
declare r jsonb; w text := public.score_period('titan_free', now());
begin
	assert (select count(*) from public.leaderboard where period = w) = 2, 'public ranking';
	r := public.my_rank('titan_free', w);
	assert r ->> 'rank' = '2' and r ->> 'total' = '2' and r -> 'team' = '[]', r::text;
	assert public.my_rank('echo', '2026-01-01') is null, 'no score';
	begin
		perform 1 from public.scores;
		assert false, 'scores are read through the view';
	exception when insufficient_privilege then null;
	end;
	begin
		insert into public.scores values ('00000000-0000-0000-0000-00000000000a', 'well', 'all',
			50, '[]', 1, 1, '0.1.0', 1, gen_random_uuid());
		assert false, 'a client cannot write a score';
	exception when insufficient_privilege then null;
	end;
	begin
		update public.leaderboard set score = 1;
		assert false, 'nor through the view';
	exception when insufficient_privilege or object_not_in_prerequisite_state
		or feature_not_supported then null;
	end;
	begin
		perform public.submit_score_apply(auth.uid(), '{}', null);
		assert false, 'only the Edge Function applies submissions';
	exception when insufficient_privilege then null;
	end;
	begin
		update public.config set value = '0';
		assert false, 'config is read only';
	exception when insufficient_privilege then null;
	end;
	begin
		perform 1 from public.submissions;
		assert false, 'the log is private';
	exception when insufficient_privilege then null;
	end;
end $$;

set local role anon;
do $$
begin
	assert (select count(*) from public.leaderboard) > 0, 'ranking readable without account';
	begin
		perform public.my_rank('well', 'all');
		assert false, 'my_rank needs an account';
	exception when insufficient_privilege then null;
	end;
end $$;

rollback;
\echo 'scores: OK'
