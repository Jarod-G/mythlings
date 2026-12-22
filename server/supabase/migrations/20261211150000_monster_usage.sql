-- E9-5: which monsters dominate the top 100, to target patches. Aggregates of the teams already
-- stored: no player id or name. Designers only (dashboard, weekly job): an open period's teams are
-- not public (C4 §6).

insert into public.config (key, value) values ('usage_alert_share', '0.4')
on conflict (key) do nothing;

-- Per mode and period: in how many of the top 100 teams each monster plays.
create view public.monster_usage as
with ranked as (
	select s.mode, s.period, s.team,
		row_number() over (partition by s.mode, s.period
			order by s.score desc, s.team_power, s.attempts, s.created_at, s.player_id) as rank
	from public.scores s
), top as (
	select r.*, count(*) over (partition by r.mode, r.period) as teams
	from ranked r where r.rank <= 100
)
select t.mode, t.period, u.unit ->> 'monster_id' as monster_id,
	-- Two copies in one team count once.
	count(distinct t.rank)::integer as teams_with,
	t.teams::integer as teams,
	round(count(distinct t.rank)::numeric / t.teams, 4) as usage
from top t
cross join lateral jsonb_array_elements(
	case when jsonb_typeof(t.team) = 'array' then t.team else '[]'::jsonb end) as u (unit)
group by t.mode, t.period, u.unit ->> 'monster_id', t.teams;

-- The monsters over the threshold in the Balanced Titan of the last closed week.
create view public.monster_usage_alerts as
select m.*
from public.monster_usage m
where m.mode = 'titan_balanced'
	and m.period = (select max(s.period) from public.scores s
		where s.mode = 'titan_balanced' and public.score_period_closed(s.mode, s.period))
	and m.usage > (select (value #>> '{}')::numeric from public.config
		where key = 'usage_alert_share');

revoke all on public.monster_usage, public.monster_usage_alerts from public, anon, authenticated;
grant select on public.monster_usage, public.monster_usage_alerts to service_role;
