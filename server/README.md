# Server (Supabase)

Only anonymous accounts and, later, leaderboards (contract C4). The game runs on the phone.

## Local

With Docker running, from `server/`:

```sh
npx -y supabase@3.4.0 start     # applies supabase/migrations on a fresh database
npx -y supabase@3.4.0 db reset  # re-applies them (wipes the local data)
docker exec -i supabase_db_mythlings psql -U postgres < tests_rls.sql
```

Copy `config/env.example` to `config/env.cfg` (ignored by git) and fill the URL and the **anon** key
shown by `npx -y supabase@3.4.0 status`. Without that file the game stays offline.

Never put the `service_role` key in the repository or in the game.
