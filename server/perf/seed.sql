-- Seed of the DB audit (E14-1): 10k players, 20 scores each (200k). Run on the `perf` database, see server/README.md.
\set ON_ERROR_STOP on

-- Seed: 10k players, 20 scores each (200k).
insert into auth.users (id)
	select ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid from generate_series(1, 10000) i;
insert into public.players (id, pseudo, storyteller_rank, seen_at)
	select ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid, 'Joueur' || i,
		1 + (random() * 60)::int, now() - random() * interval '20 days'
	from generate_series(1, 10000) i;
create temp table periods as
	select 'well'::text as mode, 'all'::text as period
	union all select 'echo', to_char(current_date - d, 'YYYY-MM-DD') from generate_series(0, 9) d
	union all select 'titan_free', to_char(current_date - 7 * w, 'IYYY-"W"IW') from generate_series(0, 3) w
	union all select 'titan_balanced', to_char(current_date - 7 * w, 'IYYY-"W"IW') from generate_series(0, 4) w;
insert into public.scores (player_id, mode, period, score, team, team_power, attempts, game_version, seed, submission_id)
	select ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid, p.mode, p.period,
		(random() * 1000000)::bigint, '[{"monster_id":"ember_fox","level":30}]'::jsonb,
		1000 + (random() * 5000)::int, 1 + (random() * 3)::int, '0.1.0', i, gen_random_uuid()
	from generate_series(1, 10000) i cross join periods p;
analyze public.scores; analyze public.players;
