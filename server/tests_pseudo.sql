-- Checks of the player names, in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values ('00000000-0000-0000-0000-00000000000a');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

insert into public.players (id) values ('00000000-0000-0000-0000-00000000000a');

do $$
declare v_name text;
begin
	select pseudo into v_name from public.players;
	assert v_name ~ '^Conteur-[0-9]{4}$', 'a new player has a default name: ' || v_name;

	foreach v_name in array array['Lune', 'Éloïse', 'Zoé la Fée', 'a_b-1', 'Œuf', repeat('é', 16)]
	loop
		update public.players set pseudo = v_name;
	end loop;

	foreach v_name in array array['ab', repeat('a', 17), ' Lune', 'Lune ', 'Lune!', E'a\nbc', '×÷×',
		'CONNARD77', 'Le Bâtard', 'e n c u l é', 'xNaziX']
	loop
		begin
			update public.players set pseudo = v_name;
			assert false, 'refused: ' || v_name;
		exception when check_violation then null;
		end;
	end loop;

	begin
		update public.players set pseudo = null;
		assert false, 'no empty name';
	exception when not_null_violation then null;
	end;
	begin
		perform 1 from public.pseudo_blocklist;
		assert false, 'the list is private';
	exception when insufficient_privilege then null;
	end;
end $$;

rollback;
\echo 'pseudo: OK'
