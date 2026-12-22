-- Checks of monster_usage, in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
delete from public.scores;

insert into auth.users (id) select ('00000000-0000-0000-0000-00000000540' || n)::uuid
	from generate_series(1, 5) n;
insert into public.players (id) select ('00000000-0000-0000-0000-00000000540' || n)::uuid
	from generate_series(1, 5) n;

-- A closed week of 5 teams: the fox in all of them (twice in team 1), the sprite in 2 (40 %: no
-- alert), the hare in 3 (teams 1, 4 and 5), the ram in 4 (teams 2 to 5).
insert into public.scores (player_id, mode, period, score, team, team_power, attempts,
	game_version, seed, submission_id)
select ('00000000-0000-0000-0000-00000000540' || n)::uuid, 'titan_balanced', '2020-W01', n,
	jsonb_build_array(jsonb_build_object('monster_id', 'ember_fox'),
		jsonb_build_object('monster_id', case when n = 1 then 'ember_fox'
			when n <= 3 then 'tide_sprite' else 'storm_hare' end),
		jsonb_build_object('monster_id', case when n = 1 then 'storm_hare' else 'granite_ram' end)),
	1, 1, '0.1.0', 1, gen_random_uuid()
from generate_series(1, 5) n;

do $$
begin
	assert (select teams_with = 5 and teams = 5 and usage = 1 from public.monster_usage
		where monster_id = 'ember_fox'), 'fox, once per team';
	assert (select usage = 0.4 from public.monster_usage where monster_id = 'tide_sprite'), 'sprite';
	assert (select usage = 0.6 from public.monster_usage where monster_id = 'storm_hare'), 'hare';
	assert (select array_agg(monster_id order by monster_id)
			= array['ember_fox', 'granite_ram', 'storm_hare']
		from public.monster_usage_alerts), 'over 40 % only';
end $$;

set local role authenticated;
do $$
begin
	begin
		perform 1 from public.monster_usage;
		assert false, 'a player can read the usage';
	exception when insufficient_privilege then null;
	end;
	begin
		perform 1 from public.monster_usage_alerts;
		assert false, 'a player can read the alerts';
	exception when insufficient_privilege then null;
	end;
end $$;
reset role;

rollback;
