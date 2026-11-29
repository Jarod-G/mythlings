# Server (Supabase)

Only anonymous accounts and leaderboards (contract C4). The game runs on the phone.

## Local

With Docker running, from `server/`:

```sh
npx -y supabase@3.4.0 start     # applies supabase/migrations on a fresh database
npx -y supabase@3.4.0 db reset  # re-applies them (wipes the local data)
docker exec -i supabase_db_mythlings psql -U postgres < tests_rls.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_scores.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_server_state.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_pseudo.sql
```

A local database made before the current migrations (tables `team_snapshots`…) needs the `db reset`.

Edge Function tests, from the repo root (Node 24):

```sh
node --test "server/supabase/functions/**/*.test.ts"
```

## Online project

Once, then after each change, from `server/` (project admin):

```sh
npx -y supabase@3.4.0 link --project-ref <ref>
npx -y supabase@3.4.0 db push
npx -y supabase@3.4.0 functions deploy submit_score
```

Enable anonymous sign-ins in the dashboard (Authentication).

## Player names

Same rules in `core/net/pseudo_rules.gd` and the `pseudo` migration. A new blocked word goes in
`data/pseudo_blocklist.csv` and in the `pseudo_blocklist` table (new migration; update the test).

## Scores

`submit_score` is the only writer of `scores`; clients read the `leaderboard` view and `my_rank`. Limits
(plausibility, rate limit, grace delay, minimum game version) are rows of the `config` table, editable in the
dashboard.

Copy `config/env.example` to `config/env.cfg` (ignored by git) and fill the URL and the **anon** key
shown by `npx -y supabase@3.4.0 status`. Without that file the game stays offline.

Never put the `service_role` key in the repository or in the game.
