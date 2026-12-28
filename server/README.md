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
docker exec -i supabase_db_mythlings psql -U postgres < tests_weekly.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_avatar.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_perf.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_usage.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_arena.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_saves.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_player_public.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_account.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_reports.sql
docker exec -i supabase_db_mythlings psql -U postgres < tests_migrations.sql
```

A local database made before the current migrations (tables `team_snapshots`…) needs the `db reset`.

Edge Function tests, from the repo root (Node 24):

```sh
node --test "server/supabase/functions/**/*.test.ts"
```

## Online project

Once, then after each change, **from `server/`** on an up-to-date `main` (project admin). Always pass `--remote`
(without it `db push` targets the local database), and check that the target is "Mythlings Project":

```sh
npx -y supabase@3.4.0 link --project-ref <ref>
npx -y supabase@3.4.0 projects list   # the linked project is "Mythlings Project"
npx -y supabase@3.4.0 db push --remote
npx -y supabase@3.4.0 functions deploy submit_score
npx -y supabase@3.4.0 functions deploy arena_submit
```

Enable anonymous sign-ins in the dashboard (Authentication).

**Migrations are not applied by CI**: a merged PR that adds a file to `supabase/migrations/` is live only after a project admin runs `db push` (and `functions deploy` for a changed function). The PR says so, and the game must keep working before that push (E6-30: an avatar the server does not know yet is dropped quietly, it does not touch the name). CI does not hold the database password or an access token, and an automatic push on merge would put an unreviewed schema change in production.

`.github/workflows/db-push-check.yml` (daily, or by hand) compares the applied migrations
(`applied_migrations()`, `service_role` only) with `supabase/migrations/` on `main`. A file missing for more
than a day opens one issue "db push needed" with the commands; it closes once all is applied. It never
pushes. Edge Function versions cannot be read with that key: the issue only lists those changed since the
last applied migration, so a change to a function alone raises nothing.

## Email accounts (E14-11)

Dashboard, Authentication:
- Providers: Email on, "Confirm email" on, password minimum 8. Anonymous sign-ins stay on.
- Email templates, in French, with the code `{{ .Token }}` instead of a link (the game asks for it, no redirect URL needed):
  - "Change email address": subject `Votre code Mythlings`, body `<p>Votre code pour sécuriser votre compte : <b>{{ .Token }}</b></p>`.
  - "Reset password": same subject, body `<p>Votre code pour choisir un nouveau mot de passe : <b>{{ .Token }}</b></p>`.
- Rate limits: the built-in sender allows very few emails per hour; set a custom SMTP before opening to testers.
- `db push` adds `delete_account()`, the only way a player deletes their account (no service key in the game).

## Weekly job

`.github/workflows/weekly.yml` calls `weekly_maintenance` on Monday after the reset (level cap, reference
rank, purge of old Echo scores) and only reads the server on Thursday, so that the Free project stays active.
It can be started by hand (Actions → Weekly maintenance → Run workflow). The Titan and its affix need no
job: the game derives them from the week. Once:

1. `db push` (above);
2. add the `SUPABASE_SERVICE_ROLE_KEY` secret on GitHub (`SUPABASE_URL` and `SUPABASE_ANON_KEY` are already used by the APK build);
3. at launch, set the `config` row `launch_date` to the day, as a JSON string (`"2027-03-01"`).

GitHub disables scheduled workflows after 60 days without activity in the repository: re-enable it in the
Actions tab if that happens.

## Monster usage

`monster_usage` (dashboard, SQL editor) gives, per mode and period, the share of the top 100 teams each
monster plays in; `monster_usage_alerts` lists those over `config.usage_alert_share` in the Balanced Titan
of the last closed week, which the weekly job turns into a warning. Aggregates only; players cannot read
them.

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

## Performance audit

`server/perf/` holds the scripts of `docs/PERF_DB.md` (seed of 10k players and 200k scores, the plans of every query, candidate rewrites). Run them on a scratch `perf` database, never on the dev one.

## Arena

Contract C5. Players have no write right: the `arena_*` functions and the `arena_submit` Edge Function
write. A season is closed by the first arena call of the next month (no job). Settings: `config` rows
`arena` and `arena_grades`. Suspicious results are only listed in `arena_fights.flags`.

## Problem reports

Players send them from the game (C6); only the dashboard reads them. `db push` first.

1. Dashboard → **Table Editor** → `problem_reports`, or **SQL editor**:
   `select created_at, message, screen, game_version, device_model, android_version, state from public.problem_reports order by created_at desc;`
2. The picture of one (SQL editor): `select encode(picture, 'base64') from public.problem_reports where report_id = '<id>';`,
   then paste `data:image/jpeg;base64,<result>` in the browser's address bar.
3. The repository is public: never copy a report, an id or a picture into an issue, a commit, a log or a CI artifact.
   Describe the bug in your own words.

The weekly job removes reports after 90 days (`config.report_keep_days`); 5 a day per player (`report_daily_limit`).
