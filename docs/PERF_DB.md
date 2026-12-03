# Database and network audit (E14-1)

Nothing is changed by this story: it measures, then ranks the fixes (each one is for a later story).
Supabase Free, one Postgres. Figures: Postgres 17 (the `supabase/postgres` image), 10 000 players and
200 000 scores (each player: 1 Well, 10 Echo days, 4 Titan free and 5 Titan balanced periods), warm
cache, `EXPLAIN (ANALYZE, BUFFERS)`.

## Reproduce

```sh
docker exec -i supabase_db_mythlings psql -U postgres -c "create database perf"
docker exec -i supabase_db_mythlings psql -U postgres -d perf < server/perf/stub.sql     # auth.users, auth.uid()
for f in server/supabase/migrations/*.sql; do docker exec -i supabase_db_mythlings psql -U postgres -d perf < $f; done
docker exec -i supabase_db_mythlings psql -U postgres -d perf < server/perf/seed.sql     # 10k players, 200k scores
docker exec -i supabase_db_mythlings psql -U postgres -d perf < server/perf/queries.sql  # the plans below, rolled back
docker exec -i supabase_db_mythlings psql -U postgres -d perf < server/perf/candidates.sql
docker exec -i supabase_db_mythlings psql -U postgres -c "drop database perf"
```

A scratch database: the dev one is left alone (its schema may be older than the migrations).

## Queries

| # | Query (caller) | Time | Plan |
| --- | --- | --- | --- |
| 1 | `leaderboard` top 100, `GET /rest/v1/leaderboard` (Well) | **76 ms** | index scan of the period, hash join `players`, **window over all 10 000 rows**, sort, limit |
| 2 | same, current Titan week | **83 ms** | same |
| 3 | `my_rank` RPC (Well / Echo) | **26 to 35 ms** | the same view, filtered on the player *after* the window, plus a `count(*)` of the period (4.6 ms) |
| 4 | `players` select own (RLS) | 0.02 ms | primary key |
| 5 | `players` update own: name, avatar, rank (RLS) | 0.6 ms | primary key (trigger `touch_player` on the rank) |
| 6 | `server_state` RPC | 0.2 ms | 2 reads of `config` (10 rows) |
| 7 | `config` select | 0.01 ms | seq scan, 10 rows |
| 8 | `submit_score_apply` (new best), `POST /functions/v1/submit_score` | 10 ms | lock, 1 select, rate limit (0.03 ms), 2 inserts, then the rank by the view |
| 9 | rate limit count on `submissions` | 0.03 ms | `submissions_player_idx`, index only |
| 10 | `weekly_maintenance` | 2 ms + purge | median of ranks: seq scan of `players` (1.9 ms) |
| 11 | purge of old Echo scores | 23 ms for 40 000 rows | `scores_ranking_idx` |

Everything per player or per config is under 1 ms. The two reads of a ranking (1 to 3) and the rank in
a submission (8) are the only ones that grow with the number of players.

### Why the ranking is slow

`leaderboard` is a view with `row_number() over (partition by mode, period order by ...)`. A filter on
`mode` and `period` goes in, but the window still numbers every row of the period, and the column
`team` calls `score_period_closed(mode, period)` **once per row** (10 000 calls, 24 800 buffers, 60 of
the 72 ms), although the answer is the same for the whole period. `my_rank` and the rank of a
submission pay the same for one row. Cost grows linearly: about 0.8 s per call at 100 000 players (extrapolated, not measured).

## RLS and indexes

- `players`: the three policies use `(select auth.uid())`, evaluated once, not per row. Primary key
  lookups, 0.02 ms. Good.
- `scores`, `submissions`, `pseudo_blocklist`: RLS on, no grant to `anon` / `authenticated`: read only
  through `leaderboard` / `my_rank` (owner rights) and written by `submit_score_apply` (service role). No
  per-row policy cost.
- `config`: `using (true)`, 10 rows. Good.
- `scores_ranking_idx (mode, period, score desc, team_power, attempts, created_at)` matches the order of
  the ranking up to the last tie-break (`player_id`): usable for a top-N by an incremental sort.
- `players.seen_at` / `storyteller_rank` have no index: the weekly median is a seq scan (1.9 ms at 10k,
  about 20 ms at 100k, once a week). Not worth an index.
- Seq scans seen: `config` (10 rows) and the `players` scans above. No other.
- Growth: `submissions` rows with an answer are **never deleted** (the unanswered ones are). One row per
  accepted submission, for good. `scores` of Titan periods are never purged either (only Echo, 30 days).

## Client calls per session

Counted in `core/net` and `scenes/main.gd` (REST calls to Supabase; the update check goes to GitHub).

| Moment | Calls |
| --- | --- |
| Launch, already signed in | `server_state` (1), `PATCH players` for the Storyteller rank (**1, on every launch and every resume**), claim of Titan ranks (0 to 4 `my_rank`, cached 5 min), Well catch-up (1 `my_rank` if a Well floor is held, then a submission if the server lacks it), name / avatar `PATCH` (0, only when pending). A token refresh (1) when the session expired. First launch: sign-up, profile `POST` (2). |
| Resume from the background | the same list again, minus the Well catch-up: `server_state` + rank `PATCH` each time, even a 2-second app switch |
| A fight | 0 when it is not a score mode; otherwise 1 `submit_score` (the queue is flushed at once, then every 30 s only when it holds something: 0 calls when empty) |
| Open a leaderboard | 2: `my_rank` and `leaderboard` top 100 (cached 5 min, dropped when the player's own score is accepted) |
| Titan screen | claim of ranks: up to 4 `my_rank`, cached 5 min |

No N+1: each screen asks one list and one rank. The 30 s timer costs nothing when idle.

## Fixes, ranked by expected gain

1. **Rewrite `leaderboard` reads** (large: 76 to 83 ms to about 3 ms at 10k, and constant in the number
   of players). Take the 100 first rows of `scores` in index order (`order by score desc, team_power,
   attempts, created_at, player_id limit 100`), number them, then join `players` and compute the
   closed flag **once** per request. Measured in `server/perf/candidates.sql`: 3.3 ms.
2. **`my_rank` as a count** (26 to 35 ms to 2 to 9 ms, 9 ms for the worst case, a player near the
   bottom; it follows the player's rank, not the number of players): `1 + count(*)` of the rows before
   the player's `(score, team_power, attempts, created_at, player_id)` through the same index, and drop the
   second `count(*)` (4.6 ms) by caching the period size in the response of the list. Measured: 1.7 ms
   (rank 1 456) and 9.4 ms (rank 4 380).
3. **Use that rank in `submit_score_apply`** instead of the view (the end of its 10 ms), same gain.
4. **Send the Storyteller rank less often** (one `PATCH` fewer on most resumes): when the rank changed,
   or at most once per game day. Not "only when it changed": that `PATCH` also sets `seen_at`
   (`touch_player`), which the weekly median of active players reads, so a player with a stable rank would
   look inactive after the active window. Keep the last accepted rank and day on the device. And do not
   call `server_state` again for 5 minutes after a resume.
5. **Purge old rows** in `weekly_maintenance`: `submissions` with an answer older than a few days (they only
   serve an idempotent retry), and Titan scores older than a limit. That limit must outlast the claims:
   `TitanRanks.weeks_to_claim` also claims the last week a player played, whatever its age, so a player
   back after a month would lose that reward if the row was gone. The number of weeks to keep (a `config`
   value) and what a late claim becomes are a human call, to settle in E14-2 before any purge of scores.
   The `submissions` purge has no such effect and can go first.
6. Keep an eye on `players` seq scans once there are 100 000 players (weekly median only): an index on
   `(seen_at) where storyteller_rank is not null` if it ever matters.

Not worth doing: indexes on `config`, `players` (already keyed), more RLS changes (already `(select auth.uid())`).

## After E14-2 (migration `20261204000000_perf.sql`)

Same seeded database, `server/perf/queries_after.sql`. Results are unchanged (`server/tests_perf.sql` checks the rank
of every score, the view, `my_rank` key by key, the rank in a submission answer and the purge against the
window they replace).

| Query | Before | After |
| --- | --- | --- |
| `leaderboard` view, top 100 (what the client calls, contract C4) | 76 to 83 ms | **17.6 ms** (the closed flag is computed once per period) |
| `my_rank` | 26 to 39 ms | **1.1 to 3.4 ms** (a count through the ranking index) |
| `submit_score_apply` (new best) | 10 ms | **1.8 ms** |
| `weekly_maintenance` | 2.0 ms | 2.0 ms, plus the purge of answered submissions older than 14 days (`config.submission_keep_days`) |

Not done, waiting for a decision:

- **`leaderboard_top` RPC** (top 100 in 1.7 ms instead of 17.6): it replaces the `GET /rest/v1/leaderboard?...` of
  contract C4 §6, which is frozen. The change is small (one function, one client line) but a contract change.
- **Purge of Titan scores**: the number of weeks to keep, and what a late claim becomes.
- **Rank PATCH once a day / `server_state` for 5 minutes** went to the client in E14-3.
