-- Plans after the E14-2 migration (20261204000000_perf.sql), on the seeded `perf` database, see docs/PERF_DB.md.
\set ON_ERROR_STOP on
\pset pager off
begin;
create temp table cur as select public.score_period('titan_free', now()) as week;
select * from cur \gset
\echo '=== 1 view top 100 (still there, closed flag once per period)'
explain (analyze, costs off) select * from public.leaderboard where mode = 'well' and period = 'all' order by rank asc limit 100;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000004242","role":"authenticated"}', true);
\echo '=== 3 my_rank well (player at rank ~4400)'
explain (analyze, costs off) select public.my_rank('well', 'all');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000009999","role":"authenticated"}', true);
\echo '=== 3b my_rank well (another player)'
explain (analyze, costs off) select public.my_rank('well', 'all');
reset role;
\echo '=== 8 submit_score_apply (new best)'
explain (analyze, costs off) select public.submit_score_apply('00000000-0000-4000-8000-000000004242'::uuid,
	jsonb_build_object('submission_id', gen_random_uuid(), 'mode', 'well', 'period', 'all', 'score', 2000000,
	'team', '[{"monster_id":"ember_fox"}]'::jsonb, 'team_power', 5000, 'attempts', 1, 'game_version', '0.1.0', 'seed', 1), null);
\echo '=== 10 weekly_maintenance (with the submissions purge)'
explain (analyze, costs off) select public.weekly_maintenance();
rollback;
