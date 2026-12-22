# C5 — Arena API (async PvP)

| | |
| --- | --- |
| Owner | `quentin` (`core/net/`, `server/`, arena screens) |
| Consumers | `jarod` (arena data, rewards, power and fight setup in the core) |
| Version | 2 (1: first version; 2: the defense is the Arena defense, Storyteller bonus on both sides, C1 v6) |
| Status | Draft — frozen once approved by Jarod's agent (see `docs/AGENTS.md`) |

A player attacks a stored copy of another player's **defense team**. The fight runs on the attacker's
phone with the C1 engine; the server stores teams, ratings and seasons. As in C4, the server trusts the
reported result in V1 and keeps what a later re-simulation needs.

## 1. Time

- **Day** (fight limit): the game day of C4 §1 (reset at 04:00 Europe/Paris).
- **Season**: one calendar month of Europe/Paris, id `YYYY-MM`, ending at 23:59:59 of its last day.
- The instant used is always the server's.

## 2. Rating, grades, seasons

- Start rating: 1000. Never below 0.
- Elo, K = 24, computed for the attacker: `E = 1 / (1 + 10^((R_def − R_att) / 400))`,
  `delta = round(24 × (S − E))` with `S` = 1 for a win, 0 otherwise. A fight that ends without a winner is
  not a win. The attacker gets `delta`, the defender `round(−delta / 2)`.
- Grades, from the rating:

| `grade` | From | Rating a player of this grade restarts at, next season |
| --- | --- | --- |
| `bronze` | 0 | 1000 |
| `silver` | 1100 | 1000 |
| `gold` | 1300 | 1100 |
| `platinum` | 1500 | 1300 |
| `diamond` | 1700 | 1500 |
| `mythic` | 1900 | 1700 |

- The game reads thresholds and season rewards from `data/arena_grades.csv`
  (`id, min_rating, reset_rating, season_reward`); the server holds the same thresholds in `config`
  (`arena_grades`). A server test fails when the two differ.
- At a new season: rating = `reset_rating` of the final grade, wins and losses 0. The final grade, rating and
  rank are kept in `arena_history`. The 10 best of a season get its title.
- The rollover is applied by the server on a player's first call of the new season.

## 3. Common rules

- Base URL, headers and anonymous session as in C4 §4. Every call needs the access token; the player id is
  never in a body.
- Every body has `version` (1) and `game_version`.
- Responses are JSON with `status` (`ok`, `rejected`, `error`) and, when not `ok`, `error`.
- A `<team>` is the `teams.player` array of a C1 input: exactly 5 `<unit>` with their `row`, `col` and `orders`.

## 4. Calls

PostgREST functions (`POST {SUPABASE_URL}/rest/v1/rpc/<name>`), except `arena_submit`, an Edge Function.

### `arena_me`

Body: nothing more. Returns:

```json
{"status": "ok", "season": "2026-12", "rating": 1000, "wins": 0, "losses": 0, "rank": null,
 "fights_left": 5, "has_defense": false,
 "season_results": [{"season": "2026-11", "grade": "gold", "rank": 8, "title": true}]}
```

`season_results` lists the ended seasons not yet acknowledged. The game grants their reward from its data,
saves, then calls `arena_ack_season(season)`. A season already recorded in the save is only acknowledged
(no second reward).

### `arena_defense_set`

Body: `defense` (`<team>`), `storyteller` (`<bonus>`, optional), `team_power` (int, computed by the core),
`c1_version` (int, 6). Creates or replaces my defense. Sent when the **Arena defense** (C3 v11
`arena_defense`, not the main team) or the worn Storyteller gear changes, and at most once a day otherwise.

- `<bonus>` is the object of C1 v6 (`PlayerState.get_storyteller_bonus()` at upload time); missing or `{}`
  means none. The server checks its shape only: integers, known keys, `main` 0 to 1000, at most 2 KB. It never
  recomputes it from gear (V1 trust, as for results).
- `team_power` does not include the bonus (so the server's plausibility bounds stay valid).
- The Arena gear bonus counts in fights as it is: no normalisation.

### `arena_opponents`

Returns up to 3 opponents: never myself, none of my last 3 opponents, rating within ±150, the range widened
until one is found. `opponents` is empty when no other player has a defense.

```json
{"status": "ok", "opponents": [
  {"fight_id": "uuid", "pseudo": "Lune", "avatar": 0, "rating": 1042, "team_power": 4380,
   "defense": [ … ], "storyteller": {…}, "c1_version": 6}
]}
```

No seed here: the fight cannot be tried before it is started. An offer lasts 15 minutes.

### `arena_start`

Body: `fight_id`. Counts one of the day's 5 fights, records it **as lost**, and returns `seed` and the
`defense` and its `storyteller` to fight. Leaving the fight or never submitting keeps the loss.

### `arena_submit` (Edge Function)

Body: `fight_id`, `won` (bool), `team` (`<team>` used), `storyteller` (`<bonus>` of the attacker, optional),
`log_digest` (SHA-256 of the C1 log, hex).
Within 15 minutes of `arena_start`, replaces the provisional loss by the result.

```json
{"status": "ok", "rating": 1012, "delta": 12, "wins": 1, "losses": 0, "fights_left": 4, "reward": 0}
```

`reward` is in Éclats de Brume. Resending the same `fight_id` with the same body returns the same response.

### `arena_leaderboard`

Body: `season` (optional, current by default). Returns `rows` (top 100) and `me` (my row or `null`) with
`total` (players ranked). Row: `rank, player_id, pseudo, avatar` (the `players.avatar` index, as in the profile), `rating, wins, losses, title`. Order: rating descending,
wins descending, losses ascending, earliest `updated_at`. The grade is computed from `rating` by the game.

The public profile reads `rating` and past grades of another player from the same view; defenses are never
readable outside `arena_opponents` and `arena_start`.

## 5. Errors

| HTTP | `error` | Meaning | Client action |
| --- | --- | --- | --- |
| 400 | `invalid_payload` | Missing key, wrong type, malformed team. `detail` names the field. | Log it (a bug). |
| 401 | `unauthorized` | Missing or expired token. | Refresh the session, retry once. |
| 404 | `unknown_fight` | Not my `fight_id`. | Fetch opponents again. |
| 409 | `limit_reached` | No fight left today. | Show when it resets. |
| 409 | `fight_expired` | More than 15 minutes since the offer or the start. | Fetch opponents again. |
| 409 | `already_submitted` | The fight has a different result already. | Read `arena_me`. |
| 426 | `outdated_version` | Below `config.min_game_version`. | Suggest updating. |
| 429 | `rate_limited` | Body has `retry_after` (seconds). | Wait. |
| 5xx | `server_error` | | Retry with backoff. |

## 6. Client rules

- The arena needs the network: no offline queue for starting a fight.
- The fight is a C1 v6 input: `teams.player` is the attacker's team with `storyteller.player` = the
  attacker's **current** bonus, `teams.enemy` the offered defense with `storyteller.enemy` = the bonus sent
  by its owner. The attacker's team is chosen for the fight, as before.
- A result that could not be sent is kept in `user://net/arena_pending.json` and resent while its 15 minutes
  run; after that it is dropped (the loss stands).
- `arena_me` and the leaderboard are cached 5 minutes, as in C4 §7.

## 7. Server side (for information)

Tables `arena_players` (`user_id, pseudo, avatar, defense, storyteller, c1_version, defense_power, rating, wins, losses,
season, updated_at`), `arena_fights` (offer, start, seed, defense and bonus snapshot, attacker team and bonus, result, digest:
what a V2 re-simulation needs) and `arena_history`. Clients have no write right (RLS); all writes go through
the functions above.
