-- Checks of applied_migrations (#954), in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;

set local role service_role;
do $$
begin
	assert '20261228000000' = any(public.applied_migrations()), 'lists itself';
end
$$;
reset role;

set local role authenticated;
do $$
begin
	begin
		perform public.applied_migrations();
		assert false, 'a player reads the migrations';
	exception when insufficient_privilege then null;
	end;
end
$$;
reset role;

set local role anon;
do $$
begin
	begin
		perform public.applied_migrations();
		assert false, 'anon reads the migrations';
	exception when insufficient_privilege then null;
	end;
end
$$;
reset role;

rollback;
