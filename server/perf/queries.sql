-- Plans of every query of the game on the seeded `perf` database (E14-1), see docs/PERF_DB.md.
\set ON_ERROR_STOP on
\pset pager off
begin;
create temp table cur as select public.score_period('titan_free', now()) as week, to_char((now() at time zone 'Europe/Paris') - interval '4 hours', 'YYYY-MM-DD') as day;
select * from cur \gset
\echo '=== 1 leaderboard top 100 well'
explain (analyze, buffers, costs off) select * from public.leaderboard where mode = 'well' and period = 'all' order by rank asc limit 100;
\echo '=== 2 leaderboard top 100 titan_free current week'
explain (analyze, buffers, costs off) select * from public.leaderboard where mode = 'titan_free' and period = :'week' order by rank asc limit 100;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000004242","role":"authenticated"}', true);
\echo '=== 3 my_rank well'
explain (analyze, buffers, costs off) select public.my_rank('well', 'all');
\echo '=== 3b my_rank echo today'
explain (analyze, buffers, costs off) select public.my_rank('echo', :'day');
\echo '=== 4 players select own (RLS)'
explain (analyze, buffers, costs off) select * from public.players where id = '00000000-0000-4000-8000-000000004242';
\echo '=== 5 players update own (RLS)'
explain (analyze, buffers, costs off) update public.players set pseudo = 'Nouveau' where id = '00000000-0000-4000-8000-000000004242';
\echo '=== 6 server_state'
explain (analyze, buffers, costs off) select public.server_state();
\echo '=== 7 config select'
explain (analyze, buffers, costs off) select * from public.config;
reset role;

\echo '=== 8 submit_score_apply (whole call, new best)'
explain (analyze, buffers, costs off) select public.submit_score_apply('00000000-0000-4000-8000-000000004242'::uuid,
	jsonb_build_object('submission_id', gen_random_uuid(), 'mode', 'well', 'period', 'all', 'score', 2000000,
	'team', '[{"monster_id":"ember_fox"}]'::jsonb, 'team_power', 5000, 'attempts', 1, 'game_version', '0.1.0', 'seed', 1), null);
\echo '=== 9 rate limit count'
explain (analyze, buffers, costs off) select count(*), min(received_at) from public.submissions where player_id = '00000000-0000-4000-8000-000000004242' and received_at > now() - interval '10 minutes';
\echo '=== 10 weekly_maintenance'
explain (analyze, buffers, costs off) select public.weekly_maintenance();
\echo '=== 11 weekly purge'
explain (analyze, buffers, costs off) delete from public.scores where mode = 'echo' and period < to_char(current_date - 5, 'YYYY-MM-DD');
\echo '=== 12 reference rank median'
explain (analyze, buffers, costs off) select round(percentile_cont(0.5) within group (order by storyteller_rank))::integer from public.players where storyteller_rank is not null and seen_at > now() - interval '14 days';
\echo '=== 13 count of a period (my_rank total)'
explain (analyze, buffers, costs off) select count(*) from public.scores where mode = 'well' and period = 'all';
rollback;
