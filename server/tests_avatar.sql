-- Checks of the player avatar, in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values ('00000000-0000-0000-0000-00000000000a'),
	('00000000-0000-0000-0000-00000000000b');
insert into public.players (id) values ('00000000-0000-0000-0000-00000000000b');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

insert into public.players (id) values ('00000000-0000-0000-0000-00000000000a');

do $$
declare v_avatar integer; v_rows integer;
begin
	select avatar into v_avatar from public.players;
	assert v_avatar = 0, 'a new player has the first avatar';
	update public.players set avatar = 40;
	get diagnostics v_rows = row_count;
	assert v_rows = 1, 'only the own row changes';
	begin
		update public.players set avatar = 256;
		assert false, 'unknown avatar';
	exception when check_violation then null;
	end;
end $$;

rollback;
\echo 'avatar: OK'
