# C4 — Score and leaderboard API

| | |
| --- | --- |
| Owner | `quentin` (network, `core/net/`, `server/`) |
| Consumers | `jarod` (Echo E6-6, Titan E6-7, legend fatigue and tie-breaks E6-8), `quentin` (leaderboard screen E6-3, Edge Function E6-2, weekly job E6-5, telemetry E9-5) |
| Version | 1 |
| Status | Draft — frozen once approved by Jarod's agent (see `docs/AGENTS.md`) |

The game runs on the phone. Supabase only stores scores and serves leaderboards. This contract fixes:

1. what the core hands to the network layer after a ranked fight (§3);
2. the `submit_score` request and its responses (§4, §5);
3. how the top 100 and "my rank" are read (§6);
4. the client rules: cache, offline queue, retries (§7).

Every value written "from `config`" (limits, grace periods…) lives in the Supabase `config` table, not in
this contract and not in code.

## 1. Modes and periods

| `mode` | Game mode | `period` | Example | Kept score |
| --- | --- | --- | --- | --- |
| `well` | Well of Oblivion | `all` (V1: one endless leaderboard) | `all` | best floor reached |
| `echo` | Daily Echo | the game day, `YYYY-MM-DD` | `2026-11-28` | best of the day's 3 attempts (GDD §2) |
| `titan_free` | Titan of the week, Free | ISO week of the game day, `YYYY-Www` | `2026-W48` | best attempt of the week |
| `titan_balanced` | Titan of the week, Balanced | ISO week of the game day, `YYYY-Www` | `2026-W48` | best attempt of the week |

- Resets follow GDD §2: every day at **04:00 Europe/Paris**, every Monday at 04:00 Europe/Paris for the week.
  The **game day** of an instant is the date, in Europe/Paris local time, of that instant minus 4 hours. Its
  ISO week gives the week key, so a week starts on Monday at 04:00.
- Europe/Paris is UTC+1, or UTC+2 from the last Sunday of March at 01:00 UTC to the last Sunday of October at
  01:00 UTC (EU rule). The reset is therefore at 03:00 UTC in winter and 02:00 UTC in summer.
- The instant used is **server time** (E6-4), never the phone's clock. The server computes the current
  period the same way, with the `Europe/Paris` time zone of the database.
- The seasonal Well (`well_season`, period `YYYY-MM`) is V2 and will come through a new contract PR.
- One player has **one row per mode and period** in a leaderboard: their best score, with the team, power
  and attempt count of that best score.

## 2. Ranking

All modes rank the same way, from best to worst:

1. `score` descending (Well: floor reached; Echo and Titan: damage dealt, the `score` of the C1 `end` event);
2. then `team_power` ascending (lowest power wins);
3. then `attempts` ascending (fewest attempts wins);
4. then the earliest submission (`created_at`) — only so that the order is total.

Ties on 1–3 share nothing: each row gets a distinct `rank` (1, 2, 3…).

## 3. What the core hands over: a `ScoreSubmission`

After a ranked fight, the core (Jarod's side) builds a `Dictionary` and passes it to the network layer.
The core never calls the network itself.

```gdscript
ScoreService.submit(submission)   # core/net/, returns immediately, see §7
```

| Key | Type | Meaning |
| --- | --- | --- |
| `mode` | String | §1. |
| `period` | String | §1, computed by the core from server time (E6-4). |
| `score` | int ≥ 0 | §2. |
| `team` | Array of 5 `<unit>` | The team exactly as passed to the combat: the `teams.player` array of the C1 input (same `<unit>` format, same version). |
| `team_power` | int ≥ 0 | Power of that team, computed by the core. Its formula belongs to the core, not to this contract. |
| `attempts` | int ≥ 1 | Attempts used in this mode and period, **this one included**. |
| `seed` | int | The C1 input `seed`. With `team`, `game_version` and the mode's boss data, it lets the server replay the fight later (V2). |

The core submits **every** ranked attempt, not only improvements: the server keeps the best (§1) and needs
the attempt count. Unranked fights (campaign, unranked Well floors…) are never submitted.

## 4. Request: `submit_score`

```
POST {SUPABASE_URL}/functions/v1/submit_score
Authorization: Bearer <access token of the anonymous session>
apikey: <anon key>
Content-Type: application/json
```

Body = the `ScoreSubmission` of §3 plus four keys added by the network layer:

| Key | Type | Meaning |
| --- | --- | --- |
| `version` | int | Contract version, `1`. |
| `submission_id` | String | UUID v4 generated when the submission is queued. The same id is resent on every retry: the server treats it as an idempotency key. |
| `game_version` | String | `application/config/version` of `project.godot` (not set yet; E6-2 sets it), e.g. `"0.3.0"`. |
| `played_at` | String | Client time of the end of the fight, ISO 8601 UTC. Informative only: the server trusts its own clock. |

Example:

```json
{
	"version": 1,
	"submission_id": "0f8b5c4e-3a0e-4d0b-9a57-6a3f5f3f6c21",
	"game_version": "0.3.0",
	"played_at": "2026-11-28T19:42:10Z",
	"mode": "titan_free",
	"period": "2026-W48",
	"score": 18240,
	"team": [
		{"monster_id": "ember_fox", "level": 24, "row": 0, "col": 0},
		{"monster_id": "granite_ram", "level": 24, "row": 0, "col": 1},
		{"monster_id": "lantern_wisp", "level": 22, "row": 1, "col": 0, "orders": {"target": "weakest"}},
		{"monster_id": "tide_sprite", "level": 22, "row": 1, "col": 1, "orders": {"ultimate": "ally_below_30"}},
		{"monster_id": "storm_hare", "level": 23, "row": 0, "col": 2}
	],
	"team_power": 5120,
	"attempts": 2,
	"seed": 20261128
}
```

The player id is never in the body: the server takes it from the access token.

## 5. Responses

Every response body is JSON with a `status`. The client acts on the HTTP code and `error`, never on a
message text.

| HTTP | `status` | `error` | Meaning | Client action |
| --- | --- | --- | --- | --- |
| 200 | `accepted` | — | Stored. Body also has `best` (bool: it is the player's new best for this mode and period) and `rank` (int, the player's rank after this submission, or `null` if not computed). | Remove from queue; invalidate the cache of this mode and period. |
| 200 | `accepted` | — | Same `submission_id` already stored: the original response is returned again. | Same as above. |
| 400 | `rejected` | `invalid_payload` | Missing key, wrong type, unknown mode, malformed period or team. `detail` names the field. | Remove from queue, log it (it is a bug). |
| 401 | `error` | `unauthorized` | Missing or expired token. | Refresh the session, keep in queue, retry. |
| 409 | `rejected` | `period_closed` | The period ended more than the grace delay ago (`config`: `submit_grace_minutes`). | Remove from queue. |
| 422 | `rejected` | `implausible` | Fails the plausibility check (E6-2: score too high for the team and the 60 s limit, power inconsistent with the levels, attempts above the mode's maximum…). `detail` gives the rule id. | Remove from queue. No retry. |
| 426 | `rejected` | `outdated_version` | `game_version` below the minimum in `config` (`min_game_version`). | Remove from queue; the UI suggests updating. |
| 429 | `error` | `rate_limited` | Per-player limit reached (`config`: `submit_rate_limit`). Body has `retry_after` (seconds). | Keep in queue, retry after `retry_after`. |
| 5xx | `error` | `server_error` | Anything else on the server side. | Keep in queue, retry with backoff (§7). |
| — | — | — | No network, timeout, DNS… | Keep in queue, retry with backoff (§7). |

Examples:

```json
{"status": "accepted", "best": true, "rank": 37}
{"status": "rejected", "error": "implausible", "detail": "score_above_ceiling"}
{"status": "error", "error": "rate_limited", "retry_after": 60}
```

## 6. Reading leaderboards

Reads use PostgREST with the anon key and, when signed in, the access token. Both are public reads (RLS).

### Top 100

```
GET {SUPABASE_URL}/rest/v1/leaderboard?mode=eq.<mode>&period=eq.<period>&order=rank.asc&limit=100
```

`leaderboard` is a view: one row per player (their best, §1), already ranked (§2). Columns:

| Column | Type | Meaning |
| --- | --- | --- |
| `rank` | int | 1 = best. |
| `player_id` | uuid | |
| `pseudo` | String or `null` | `null` → the UI shows a generic name. |
| `score` | int | |
| `team_power` | int | |
| `attempts` | int | |
| `title_id` | String or `null` | Additive (E6-42): the title the player wears (`public_profile.title_id`); `null` or `""` for none. Absent before the migration: clients ignore an unknown or missing id. |
| `team` | Array of `<unit>` or `null` | **`null` while the period is open**; filled once it is closed (GDD §2: top 100 teams are published at reset, not during the week). Legend fatigue (E6-8) reads the closed period's top 100 from here. |

### My rank

```
POST {SUPABASE_URL}/rest/v1/rpc/my_rank
{"p_mode": "<mode>", "p_period": "<period>"}
```

Needs the access token. Returns the player's row from `leaderboard` plus `total` (number of ranked
players), with `team` filled (it is the player's own team), or `null` if they have no score for this mode and
period.

```json
{"rank": 412, "player_id": "…", "pseudo": "Lune", "score": 9100, "team_power": 4380, "attempts": 3, "team": [ … ], "total": 2731}
```

### Network API in Godot (`core/net/`)

```gdscript
ScoreService.fetch_top(mode, period)      # -> {"ok", "rows", "cached_at", "from_cache"}
ScoreService.fetch_my_rank(mode, period)  # -> {"ok", "row" (or null), "cached_at", "from_cache"}
```

Both are `await`-able and never block the game: offline, they return the cached value (`from_cache` = true),
or `ok` = false when there is none.

## 7. Client rules

### Cache

- Each read (top 100, my rank) is cached per `(mode, period)` for **5 minutes**. Within that delay, no
  request is sent.
- Offline or on error, the last cached value is shown, with its `cached_at` time.
- An `accepted` submission invalidates the cache of its `(mode, period)`.
- The cache is kept on disk in `user://net/leaderboard_cache.json`, so the last leaderboard shows after a
  restart without network.

### Offline upload queue

- `ScoreService.submit` always goes through a queue saved on disk in `user://net/score_queue.json`. It never
  fails and never waits for the network.
- The queue is sent in order (oldest first) on game start, when the network comes back, and after each new
  submission.
- Retries follow §5. Backoff after a network or server error: 30 s, then doubled, capped at 10 min.
- The queue holds at most 50 submissions; beyond that, the oldest one is dropped.
- A submission is sent to the period written in it, even after the period has changed; the server decides
  (`period_closed`).

### Files

The queue and the cache are **separate files** under `user://net/`, written and read only by `core/net/`
(plain JSON, UTF-8). They are **not part of `PlayerState`** (contract C3) nor of its encrypted save file.
Losing them loses no progress: at worst, queued submissions are lost and leaderboards are fetched again.

## 8. Server side (for information)

Not part of the interface, listed so that both sides see the plan:

- `scores` is written only by the `submit_score` Edge Function (`service_role`); clients have no write right
  (RLS, #64).
- E6-2 adapts the schema of #64 to this contract: `attempts`, `submission_id` (unique), `game_version`, the
  `team` of each score, the `leaderboard` view and the `my_rank` function. Well's `floor` becomes its `score`.
- The weekly job (E6-5) purges `echo` scores older than 30 days.
- Server re-simulation of a fight (V2) will use `team`, `seed`, `game_version` and the boss data: those
  three are stored from V1 on.

## 9. Public profile (E6-43, additive)

What a leaderboard row opens. The game writes it on its own `players` row, when it changed:

```
PATCH {SUPABASE_URL}/rest/v1/players?id=eq.<own id>
{"public_profile": {"rank": 12, "captured": 34, "title_id": "", "team": [{"id": "ember_fox", "level": 20, "stars": 2}]}}
```

`team` is the profile snapshot (C3), at most 5; the object is at most 2 KB. Others read it only through:

```
POST {SUPABASE_URL}/rest/v1/rpc/player_public
{"p_player": "<uuid>"}
```

Answer: `{"pseudo": String|null, "avatar": int, "profile": <public_profile>|null, "updated_at": String|null}`,
or `null` for an unknown player. Needs the access token. The values are the player's own claims: readers
take them field by field and never trust them for game rules.

### Storyteller (E16-16, additive)

`public_profile` may hold `storyteller`: the player's chosen look and worn gear.

```
{"rank": 12, "captured": 34, "title_id": "", "team": [...],
 "storyteller": {"look": "starlit", "worn": {
   "hat": {"model": "duelist_hat", "rarity": "legendary", "plus": 10},
   "grimoire": {"model": "chosen_book", "rarity": "rare", "plus": 0}}}}
```

- `look`: a look id (`default`, or one of `gear_collection.csv`).
- `worn`: keys among `hat`, `robe`, `cape`, `boots`, `grimoire`; a missing slot is not worn, `{}` when nothing is. `model` is a `storyteller_gear.csv` id, `rarity` one of `common`, `rare`, `epic`, `legendary`, `mythic`, `plus` an integer 0 to 10.
- The rarity aura is not sent: the reader computes it from `worn` with `StorytellerGear.aura_rarity()`.
- Size: a full example (5 team monsters, 5 slots) is about 650 bytes of compact JSON, under 1 KB as stored, within the 2 KB cap.
- Upload: with the profile snapshot, on the same triggers, and also when the worn gear or the look changes.
- Trust: the server stores it as is (no new migration). Readers check the shape: an unknown slot, model or rarity, or a `plus` out of range, drops that slot; an unknown look shows `default`.
- Compatibility: old clients ignore the key; new clients show no Storyteller when it is absent or not an object.
