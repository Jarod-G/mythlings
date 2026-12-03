-- Candidate rewrites measured for docs/PERF_DB.md (not applied: nothing changes in E14-1).
\pset pager off
\echo '=== A candidate top 100: limit on the index order, then rank and join'
explain (analyze, buffers, costs off)
select t.rank, t.mode, t.period, t.player_id, p.pseudo, t.score, t.team_power, t.attempts,
	case when public.score_period_closed('well', 'all') then t.team end as team
from (select row_number() over (order by s.score desc, s.team_power, s.attempts, s.created_at, s.player_id)::integer as rank,
		s.* from public.scores s where s.mode = 'well' and s.period = 'all'
		order by s.score desc, s.team_power, s.attempts, s.created_at, s.player_id limit 100) t
join public.players p on p.id = t.player_id order by t.rank;
\echo '=== B candidate my_rank: count of rows before the player'
explain (analyze, buffers, costs off)
select 1 + count(*) from public.scores o, public.scores me
where me.player_id = '00000000-0000-4000-8000-000000004242' and me.mode = 'well' and me.period = 'all'
 and o.mode = me.mode and o.period = me.period
 and (o.score, -o.team_power, -o.attempts, o.created_at, o.player_id) is not null
 and (o.score > me.score or (o.score = me.score and (o.team_power, o.attempts, o.created_at, o.player_id) < (me.team_power, me.attempts, me.created_at, me.player_id)));
\echo '=== B2 same for a mid-ranked player'
explain (analyze, buffers, costs off)
select 1 + count(*) from public.scores o, public.scores me
where me.player_id = '00000000-0000-4000-8000-000000004243' and me.mode = 'well' and me.period = 'all'
 and o.mode = me.mode and o.period = me.period
 and (o.score > me.score or (o.score = me.score and (o.team_power, o.attempts, o.created_at, o.player_id) < (me.team_power, me.attempts, me.created_at, me.player_id)));
