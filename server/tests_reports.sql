-- Checks of the problem reports (C6), in one transaction that is rolled back. See server/README.md.
\set ON_ERROR_STOP on
begin;
delete from public.problem_reports;

insert into auth.users (id) values ('00000000-0000-0000-0000-00000000b001'),
	('00000000-0000-0000-0000-00000000b002');

create temp table body on commit drop as select jsonb_build_object(
	'version', 1, 'report_id', gen_random_uuid(), 'message', 'broken', 'screen', 'home',
	'game_version', '9.0.0', 'android_version', '', 'device_model', '', 'picture', null,
	'state', jsonb_build_object('rank', 3, 'last_level', '', 'team', '[]'::jsonb)) as value;
grant select on body to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b001", "role": "authenticated"}';
do $$
declare
	v_body jsonb := (select value from body);
begin
	assert public.report_problem(v_body) ->> 'status' = 'ok', 'stored';
	assert public.report_problem(v_body) ->> 'status' = 'ok', 'resend';
	assert public.report_problem(v_body || '{"message": "  "}') ->> 'error' = 'invalid_payload', 'empty';
	assert public.report_problem(v_body || jsonb_build_object('message', repeat('a', 501)))
		->> 'error' = 'invalid_payload', 'too long';
	assert public.report_problem(v_body || '{"pseudo": "x"}') ->> 'error' = 'invalid_payload', 'extra key';
	assert public.report_problem(jsonb_set(v_body, '{state,email}', '"a@b.c"'))
		->> 'error' = 'invalid_payload', 'extra state key';
	assert public.report_problem(v_body || '{"picture": "aGVsbG8="}')
		->> 'error' = 'invalid_payload', 'not a picture';
	for i in 1..4 loop
		assert public.report_problem(v_body || jsonb_build_object('report_id', gen_random_uuid()))
			->> 'status' = 'ok', 'up to 5';
	end loop;
	assert public.report_problem(v_body || jsonb_build_object('report_id', gen_random_uuid()))
		->> 'error' = 'daily_limit', 'sixth';
	begin
		perform count(*) from public.problem_reports;
		assert false, 'a player reads reports';
	exception when insufficient_privilege then null;
	end;
	begin
		insert into public.problem_reports (report_id, user_id, message, screen, game_version,
				android_version, device_model, state)
			values (gen_random_uuid(), auth.uid(), 'x', 'home', '1', '', '', '{}');
		assert false, 'a player inserts directly';
	exception when insufficient_privilege then null;
	end;
end
$$;
reset role;

-- The weekly job removes what is older than 90 days, and deleting the account removes the rest.
update public.problem_reports set created_at = now() - interval '91 days'
	where report_id = (select (value ->> 'report_id')::uuid from body);
do $$
begin
	assert (select count(*) from public.problem_reports) = 5, 'five rows';
	assert (public.weekly_maintenance() ->> 'purged_reports')::integer = 1, 'purge';
	delete from auth.users where id = '00000000-0000-0000-0000-00000000b001';
	assert (select count(*) from public.problem_reports) = 0, 'cascade';
end
$$;
rollback;
