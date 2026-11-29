-- Checks of server_state, in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
update public.config set value = '34' where key = 'level_cap';

set local role anon;
do $$
declare r jsonb := public.server_state();
begin
	assert abs((r ->> 'server_time')::bigint - extract(epoch from now())) < 2, r::text;
	assert r ->> 'level_cap' = '34', r::text;
	assert r ->> 'reference_rank' = '0', r::text;
end $$;

rollback;
\echo 'server_state: OK'
