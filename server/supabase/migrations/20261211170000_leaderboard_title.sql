-- E6-42: the title a player wears (public_profile.title_id, C4 §9) shows under their name in the
-- leaderboard rows. Same view as 20261204000000_perf.sql with one column added at the end.
create or replace view public.leaderboard as
select
	row_number() over (partition by s.mode, s.period
		order by s.score desc, s.team_power, s.attempts, s.created_at, s.player_id)::integer as rank,
	s.mode, s.period, s.player_id, p.pseudo, s.score, s.team_power, s.attempts,
	case when c.closed then s.team end as team,
	p.public_profile ->> 'title_id' as title_id
from public.scores s
join public.players p on p.id = s.player_id
join (select mode, period, public.score_period_closed(mode, period) as closed
	from public.scores group by mode, period) c on c.mode = s.mode and c.period = s.period;
