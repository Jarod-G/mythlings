-- Checks of weekly_maintenance, in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
delete from public.scores;
update public.players set storyteller_rank = null;

insert into auth.users (id) select ('00000000-0000-0000-0000-00000000530' || n)::uuid
	from generate_series(1, 4) n;
insert into public.players (id) select ('00000000-0000-0000-0000-00000000530' || n)::uuid
	from generate_series(1, 4) n;

-- A player reports their own rank, which marks them as seen.
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-000000005301", "role": "authenticated"}';
update public.players set storyteller_rank = 4;
do $$
begin
	assert (select storyteller_rank = 4 and seen_at is not null from public.players), 'report';
	begin
		update public.players set seen_at = now();
		assert false, 'seen_at is writable';
	exception when insufficient_privilege then null;
	end;
	begin
		update public.players set storyteller_rank = 0;
		assert false, 'rank 0 accepted';
	exception when check_violation then null;
	end;
	begin
		perform public.weekly_maintenance();
		assert false, 'a player can run the maintenance';
	exception when insufficient_privilege then null;
	end;
end $$;
reset role;

update public.players set storyteller_rank = 8
	where id = '00000000-0000-0000-0000-000000005302';
update public.players set storyteller_rank = 20
	where id = '00000000-0000-0000-0000-000000005303';
-- Gone for a month: not counted.
update public.players set storyteller_rank = 900
	where id = '00000000-0000-0000-0000-000000005304';
alter table public.players disable trigger players_rank_seen;
update public.players set seen_at = now() - interval '30 days'
	where id = '00000000-0000-0000-0000-000000005304';
alter table public.players enable trigger players_rank_seen;

insert into public.scores (player_id, mode, period, score, team, team_power, attempts,
	game_version, seed, submission_id)
select '00000000-0000-0000-0000-000000005301', mode, period, 1, '[]', 1, 1, '0.1.0', 1,
	gen_random_uuid()
from (values
	('echo', to_char(current_date - 40, 'YYYY-MM-DD')),
	('echo', to_char(current_date - 20, 'YYYY-MM-DD')),
	('titan_free', '2020-W01'),
	('well', 'all')) as s (mode, period);

do $$
declare r jsonb;
begin
	-- Without a launch date the cap does not move.
	update public.config set value = '30' where key = 'level_cap';
	r := public.weekly_maintenance();
	assert r ->> 'level_cap' = '30', r::text;
	assert r ->> 'reference_rank' = '8', r::text;
	assert r ->> 'purged_scores' = '1', r::text;
	assert (select count(*) from public.scores) = 3, 'purge';
	assert public.weekly_maintenance() ->> 'purged_scores' = '0', 'second run';

	-- Nobody active: the last reference rank stays.
	assert public.weekly_maintenance(now() + interval '60 days') ->> 'reference_rank' = '8', 'kept';

	-- Launched on a Wednesday: the cap moves at each Monday 04:00 (Paris).
	update public.config set value = '"2026-12-02"' where key = 'launch_date';
	assert public.weekly_maintenance('2026-12-07 03:59+01') ->> 'level_cap' = '30', 'week 0';
	assert public.weekly_maintenance('2026-12-07 04:00+01') ->> 'level_cap' = '32', 'week 1';
	assert public.weekly_maintenance('2026-12-21 12:00+01') ->> 'level_cap' = '36', 'week 3';
	assert public.weekly_maintenance('2027-12-06 12:00+01') ->> 'level_cap' = '60', 'max';
	assert public.weekly_maintenance('2026-11-01 12:00+01') ->> 'level_cap' = '30', 'before';
end $$;

rollback;
\echo 'weekly_maintenance: OK'
