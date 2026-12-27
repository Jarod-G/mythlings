-- C6 (#908): problem reports. Clients only write them through `report_problem`; they are read in
-- the dashboard.

create table public.problem_reports (
	report_id uuid primary key,
	created_at timestamptz not null default now(),
	user_id uuid not null references auth.users (id) on delete cascade,
	message text not null check (char_length(message) between 1 and 500),
	screen text not null check (screen ~ '^[a-z0-9_]{1,40}$'),
	game_version text not null check (char_length(game_version) <= 20),
	android_version text not null check (char_length(android_version) <= 20),
	device_model text not null check (char_length(device_model) <= 60),
	state jsonb not null,
	picture bytea check (octet_length(picture) <= 200000)
);
create index problem_reports_by_user on public.problem_reports (user_id, created_at);

-- No policy: no client reads or writes a row.
alter table public.problem_reports enable row level security;
revoke all on public.problem_reports from public, anon, authenticated;

insert into public.config (key, value) values
	('report_daily_limit', '5'),
	('report_keep_days', '90')
on conflict (key) do nothing;

-- The width and height of a JPEG, null when the bytes are not one: read from its frame header.
create function public.jpeg_size(p_data bytea) returns integer[]
language plpgsql immutable set search_path = '' as $$
declare
	v_length integer := length(p_data);
	v_at integer := 2;
	v_marker integer;
begin
	if v_length < 4 or get_byte(p_data, 0) <> 255 or get_byte(p_data, 1) <> 216 then
		return null;
	end if;
	while v_at + 9 <= v_length loop
		if get_byte(p_data, v_at) <> 255 then
			return null;
		end if;
		v_marker := get_byte(p_data, v_at + 1);
		if v_marker between 192 and 207 and v_marker not in (196, 200, 204) then
			return array[get_byte(p_data, v_at + 7) * 256 + get_byte(p_data, v_at + 8),
				get_byte(p_data, v_at + 5) * 256 + get_byte(p_data, v_at + 6)];
		end if;
		v_at := v_at + 2 + get_byte(p_data, v_at + 2) * 256 + get_byte(p_data, v_at + 3);
	end loop;
	return null;
end
$$;
revoke execute on function public.jpeg_size(bytea) from public, anon, authenticated;

-- C6 §2: these keys and no other.
create function public.report_state_valid(p_state jsonb) returns boolean
language plpgsql immutable set search_path = '' as $$
declare
	v_unit jsonb;
begin
	if jsonb_typeof(p_state) is distinct from 'object'
		or p_state - 'rank' - 'last_level' - 'team' <> '{}'::jsonb
		or jsonb_typeof(p_state -> 'rank') is distinct from 'number'
		or jsonb_typeof(p_state -> 'last_level') is distinct from 'string'
		or (p_state ->> 'last_level') !~ '^[a-z0-9_]{0,40}$'
		or jsonb_typeof(p_state -> 'team') is distinct from 'array'
		or jsonb_array_length(p_state -> 'team') > 5 then
		return false;
	end if;
	for v_unit in select value from jsonb_array_elements(p_state -> 'team') loop
		if jsonb_typeof(v_unit) is distinct from 'object'
			or v_unit - 'monster_id' - 'level' <> '{}'::jsonb
			or jsonb_typeof(v_unit -> 'monster_id') is distinct from 'string'
			or (v_unit ->> 'monster_id') !~ '^[a-z0-9_]{1,40}$'
			or jsonb_typeof(v_unit -> 'level') is distinct from 'number' then
			return false;
		end if;
	end loop;
	return true;
end
$$;
revoke execute on function public.report_state_valid(jsonb) from public, anon, authenticated;

create function public.report_problem(p_report jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	v_player uuid := auth.uid();
	v_invalid constant jsonb := '{"status": "rejected", "error": "invalid_payload"}';
	v_id uuid;
	v_message text;
	v_picture bytea;
	v_size integer[];
	v_limit integer;
	v_count integer;
	-- The game day starts at 04:00 Europe/Paris (C4 §1).
	v_since timestamptz := (date_trunc('day', (now() at time zone 'Europe/Paris') - interval '4 hours')
		+ interval '4 hours') at time zone 'Europe/Paris';
begin
	if v_player is null then
		raise exception 'not signed in' using errcode = '42501';
	end if;
	if jsonb_typeof(p_report) is distinct from 'object'
		or p_report - array['version', 'report_id', 'message', 'screen', 'game_version',
			'android_version', 'device_model', 'state', 'picture'] <> '{}'::jsonb
		or p_report -> 'version' is distinct from '1'::jsonb
		or jsonb_typeof(p_report -> 'report_id') is distinct from 'string'
		or jsonb_typeof(p_report -> 'message') is distinct from 'string'
		or jsonb_typeof(p_report -> 'screen') is distinct from 'string'
		or jsonb_typeof(p_report -> 'game_version') is distinct from 'string'
		or jsonb_typeof(p_report -> 'android_version') is distinct from 'string'
		or jsonb_typeof(p_report -> 'device_model') is distinct from 'string'
		or not public.report_state_valid(p_report -> 'state')
		or coalesce(jsonb_typeof(p_report -> 'picture'), 'absent') not in ('null', 'string') then
		return v_invalid;
	end if;
	v_message := btrim(p_report ->> 'message', E' \t\r\n');
	if char_length(v_message) not between 1 and 500
		or (p_report ->> 'screen') !~ '^[a-z0-9_]{1,40}$'
		or char_length(p_report ->> 'game_version') > 20
		or char_length(p_report ->> 'android_version') > 20
		or char_length(p_report ->> 'device_model') > 60 then
		return v_invalid;
	end if;
	begin
		v_id := (p_report ->> 'report_id')::uuid;
		v_picture := decode(p_report ->> 'picture', 'base64');
	exception when others then
		-- The error would quote the value: nothing of a report reaches the logs.
		return v_invalid;
	end;
	if v_picture is not null then
		v_size := public.jpeg_size(v_picture);
		if octet_length(v_picture) > 200000 or v_size is null
			or v_size[1] not between 180 and 360 or v_size[2] not between 320 and 640 then
			return v_invalid;
		end if;
	end if;
	-- One report of a player at a time, so that the limit holds.
	perform pg_advisory_xact_lock(hashtextextended('report:' || v_player::text, 0));
	if exists (select 1 from public.problem_reports where report_id = v_id) then
		return '{"status": "ok"}';
	end if;
	select (value #>> '{}')::integer into strict v_limit
		from public.config where key = 'report_daily_limit';
	select count(*) into v_count from public.problem_reports
		where user_id = v_player and created_at >= v_since;
	if v_count >= v_limit then
		return '{"status": "rejected", "error": "daily_limit"}';
	end if;
	insert into public.problem_reports (report_id, user_id, message, screen, game_version,
			android_version, device_model, state, picture)
		values (v_id, v_player, v_message, p_report ->> 'screen', p_report ->> 'game_version',
			p_report ->> 'android_version', p_report ->> 'device_model', p_report -> 'state', v_picture);
	return '{"status": "ok"}';
end
$$;
revoke execute on function public.report_problem(jsonb) from public, anon, authenticated;
grant execute on function public.report_problem(jsonb) to authenticated;

-- Same function, plus the purge of old reports.
create or replace function public.weekly_maintenance(p_at timestamptz default now()) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
	-- The game day: it starts at 04:00 Europe/Paris.
	v_day date := ((p_at at time zone 'Europe/Paris') - interval '4 hours')::date;
	v_launch date;
	v_rule jsonb;
	v_weeks integer;
	v_active integer;
	v_keep integer;
	v_rank integer;
	v_purged integer;
	v_submissions integer;
	v_submission_keep integer;
	v_report_keep integer;
	v_reports integer;
begin
	select (value #>> '{}')::date into v_launch from public.config where key = 'launch_date';
	if v_launch is not null then
		select value into strict v_rule from public.config where key = 'level_cap_rule';
		-- Weekly resets since the launch (Mondays).
		v_weeks := greatest((date_trunc('week', v_day::timestamp)::date
			- date_trunc('week', v_launch::timestamp)::date) / 7, 0);
		update public.config set value = to_jsonb(least(
				(v_rule ->> 'start')::integer + (v_rule ->> 'weekly_step')::integer * v_weeks,
				(v_rule ->> 'max')::integer))
			where key = 'level_cap';
	end if;

	-- The reference rank: the median of the active players, kept while there is none.
	select (value #>> '{}')::integer into strict v_active
		from public.config where key = 'active_player_days';
	select round(percentile_cont(0.5) within group (order by storyteller_rank))::integer
		into v_rank from public.players
		where storyteller_rank is not null and seen_at > p_at - make_interval(days => v_active);
	if v_rank is not null then
		update public.config set value = to_jsonb(v_rank) where key = 'reference_rank';
	end if;

	select (value #>> '{}')::integer into strict v_keep
		from public.config where key = 'daily_score_keep_days';
	delete from public.scores
		where mode = 'echo' and period < to_char(v_day - v_keep, 'YYYY-MM-DD');
	get diagnostics v_purged = row_count;

	-- An answered submission only serves a retry of the same one, minutes later.
	select (value #>> '{}')::integer into strict v_submission_keep
		from public.config where key = 'submission_keep_days';
	delete from public.submissions
		where response is not null and received_at < p_at - make_interval(days => v_submission_keep);
	get diagnostics v_submissions = row_count;

	select (value #>> '{}')::integer into strict v_report_keep
		from public.config where key = 'report_keep_days';
	delete from public.problem_reports where created_at < p_at - make_interval(days => v_report_keep);
	get diagnostics v_reports = row_count;

	return jsonb_build_object(
		'week', public.score_period('titan_free', p_at),
		'level_cap', (select value from public.config where key = 'level_cap'),
		'reference_rank', (select value from public.config where key = 'reference_rank'),
		'purged_scores', v_purged,
		'purged_submissions', v_submissions,
		'purged_reports', v_reports);
end
$$;
