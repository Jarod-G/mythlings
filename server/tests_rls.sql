-- RLS checks of `players`, in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values
	('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');
insert into public.players (id) values ('00000000-0000-0000-0000-00000000000b');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

insert into public.players (id) values ('00000000-0000-0000-0000-00000000000a');

do $$
declare n integer;
begin
	select count(*) into n from public.players;
	assert n = 1, 'a player sees only their own row';
	update public.players set pseudo = 'Intrus' where id = '00000000-0000-0000-0000-00000000000b';
	get diagnostics n = row_count;
	assert n = 0, 'a player cannot rename another';
	begin
		insert into public.players (id) values ('00000000-0000-0000-0000-00000000000b')
			on conflict do nothing;
		assert false, 'a player cannot create the row of another';
	exception when insufficient_privilege then null;
	end;
	begin
		update public.players set created_at = now();
		assert false, 'only the name can change';
	exception when insufficient_privilege then null;
	end;
	begin
		delete from public.players;
		assert false, 'no delete';
	exception when insufficient_privilege then null;
	end;
end $$;

set local role anon;
do $$
begin
	begin
		perform 1 from public.players;
		assert false, 'without an account, no profile is readable';
	exception when insufficient_privilege then null;
	end;
end $$;

rollback;
\echo 'players RLS: OK'
