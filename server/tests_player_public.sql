-- Checks of the public profile (E6-43), in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values
	('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');
insert into public.players (id) values
	('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

do $$
declare n integer; shown jsonb;
begin
	update public.players set public_profile = '{"rank": 3}'
		where id = '00000000-0000-0000-0000-00000000000a';
	update public.players set public_profile = '{"rank": 99}'
		where id = '00000000-0000-0000-0000-00000000000b';
	get diagnostics n = row_count;
	assert n = 0, 'a player cannot write the profile of another';
	shown := public.player_public('00000000-0000-0000-0000-00000000000a');
	assert shown->'profile'->>'rank' = '3' and shown->>'updated_at' is not null, 'profile and date';
	shown := public.player_public('00000000-0000-0000-0000-00000000000b');
	assert shown is not null and shown->>'profile' is null, 'another player is readable';
	assert not shown ? 'storyteller_rank', 'public fields only';
	assert public.player_public('00000000-0000-0000-0000-00000000000c') is null, 'unknown player';
	begin
		update public.players set public_profile = jsonb_build_object('x', repeat('a', 3000))
			where id = '00000000-0000-0000-0000-00000000000a';
		assert false, 'size cap';
	exception when check_violation then null;
	end;
end $$;

-- The leaderboard rows carry the worn title (E6-42).
do $$
begin
	assert exists (select 1 from information_schema.columns where table_schema = 'public'
		and table_name = 'leaderboard' and column_name = 'title_id'), 'title_id in the leaderboard view';
end $$;

set local role anon;
do $$
begin
	begin
		perform public.player_public('00000000-0000-0000-0000-00000000000a');
		assert false, 'an account is needed';
	exception when insufficient_privilege then null;
	end;
end $$;

rollback;
\echo 'public profile: OK'
