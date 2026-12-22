-- Checks of `delete_account` (E14-11), in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values
	('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');
insert into public.saves (user_id, version, data) values
	('00000000-0000-0000-0000-00000000000a', 9, '{}'), ('00000000-0000-0000-0000-00000000000b', 9, '{}');

set local role anon;
do $$
begin
	begin
		perform public.delete_account();
		assert false, 'without an account, nothing to delete';
	exception when insufficient_privilege then null;
	end;
end $$;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
select public.delete_account();

reset role;
do $$
declare n integer;
begin
	select count(*) into n from auth.users where id in
		('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000b');
	assert n = 1, 'only the caller is deleted';
	select count(*) into n from public.saves where user_id = '00000000-0000-0000-0000-00000000000a';
	assert n = 0, 'their rows go with them';
end $$;

rollback;
\echo 'account: OK'
