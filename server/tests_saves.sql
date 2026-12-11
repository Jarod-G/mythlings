-- Checks of `saves` (E14-10), in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values
	('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');
insert into public.saves (user_id, version, data)
	values ('00000000-0000-0000-0000-00000000000b', 8, '{}');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

insert into public.saves (version, data) values (8, '{"gold": 1}');

do $$
declare n integer; before timestamptz; after timestamptz;
begin
	select count(*) into n from public.saves;
	assert n = 1, 'a player sees only their own save';
	select updated_at into before from public.saves;
	update public.saves set data = '{"gold": 2}';
	select updated_at into after from public.saves;
	assert after > before, 'the server stamps every write';
	update public.saves set data = '{}' where user_id = '00000000-0000-0000-0000-00000000000b';
	get diagnostics n = row_count;
	assert n = 0, 'a player cannot write the save of another';
	begin
		update public.saves set updated_at = now();
		assert false, 'the date is the server''s';
	exception when insufficient_privilege then null;
	end;
	begin
		update public.saves set data = jsonb_build_object('x', repeat('a', 1100000));
		assert false, 'size cap';
	exception when check_violation then null;
	end;
	begin
		delete from public.saves;
		assert false, 'no delete';
	exception when insufficient_privilege then null;
	end;
end $$;

set local role anon;
do $$
begin
	begin
		perform 1 from public.saves;
		assert false, 'without an account, no save is readable';
	exception when insufficient_privilege then null;
	end;
end $$;

rollback;
\echo 'saves: OK'
