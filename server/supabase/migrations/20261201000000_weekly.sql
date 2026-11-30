-- E6-5: the weekly maintenance (GDD §6, §9). The Titan and its affix need nothing here: the game
-- derives them from the week of the server time.

-- The game reports the Storyteller Rank of its player; `seen_at` follows each report.
alter table public.players
	add column storyteller_rank integer check (storyteller_rank between 1 and 1000),
	add column seen_at timestamptz;

grant update (storyteller_rank) on public.players to authenticated;

create function public.touch_player() returns trigger
language plpgsql set search_path = '' as $$
begin
	new.seen_at := now();
	return new;
end
$$;

create trigger players_rank_seen before update of storyteller_rank on public.players
	for each row execute function public.touch_player();

-- `level_cap_rule`: the values of data/balance.csv (level_cap_start, level_cap_weekly_step) and
-- the highest level (contract C3). `launch_date`: the game day of the launch, "YYYY-MM-DD", set by
-- hand; while null the cap is left as it is.
insert into public.config (key, value) values
	('launch_date', 'null'),
	('level_cap_rule', '{"start": 30, "weekly_step": 2, "max": 60}'),
	('active_player_days', '14'),
	('daily_score_keep_days', '30')
on conflict (key) do nothing;

-- Safe to run any number of times. Returns what it left in place.
create function public.weekly_maintenance(p_at timestamptz default now()) returns jsonb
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

	return jsonb_build_object(
		'week', public.score_period('titan_free', p_at),
		'level_cap', (select value from public.config where key = 'level_cap'),
		'reference_rank', (select value from public.config where key = 'reference_rank'),
		'purged_scores', v_purged);
end
$$;

revoke execute on function public.weekly_maintenance(timestamptz) from public, anon, authenticated;
grant execute on function public.weekly_maintenance(timestamptz) to service_role;
