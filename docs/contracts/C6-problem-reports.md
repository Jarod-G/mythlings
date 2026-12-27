# C6 — Problem reports

| | |
| --- | --- |
| Owner | `quentin` (`core/net/`, `server/`) |
| Consumers | `jarod` (short state from the player state), the screens of #908 |
| Version | 1 |
| Status | Draft — frozen once merged by a reviewer |

A player sends one report from the settings or the pause menu (#908). The game only writes; reports are
read in the Supabase dashboard only.

## 1. Call

`POST {SUPABASE_URL}/rest/v1/rpc/report_problem`, headers and anonymous session as in C4 §4. The player id
comes from the access token, never from the body.

| Key | Type | Rule |
| --- | --- | --- |
| `version` | int | 1 |
| `report_id` | uuid | Chosen by the game when the report is written; a resend with the same id stores nothing more |
| `message` | string | 1 to 500 characters after trimming |
| `screen` | string | snake_case id of the screen the player was on, at most 40 |
| `game_version` | string | at most 20 |
| `android_version` | string | at most 20, `""` when unknown |
| `device_model` | string | at most 60, `""` when unknown |
| `state` | object | §2 |
| `picture` | string or null | base64 JPEG, 180x320 to 360x640, at most 200 kB once decoded |

The body is the single argument `p_report` of the function.

## 2. State

```json
{"rank": 12, "last_level": "dunes_14", "team": [{"monster_id": "ember_fox", "level": 21}]}
```

`last_level` is the last campaign level won, `""` when none. `team` has at most 5 entries. Nothing else:
no name, pseudo, e-mail or typed text. The server refuses an unknown key.

## 3. Responses

| HTTP | `status` | `error` | Client action |
| --- | --- | --- | --- |
| 200 | `ok` | — | Stored (or already stored): remove from the queue, thank the player. |
| 200 | `rejected` | `daily_limit` | 5 reports already today (game day of C4 §1): keep in the queue, say why. |
| 200 | `rejected` | `invalid_payload` | Remove from the queue, log it without the content (it is a bug). |
| 401 | — | — | Refresh the session, keep, retry. |
| 5xx, no network | — | — | Keep, retry later. |

## 4. Offline queue

At most 3 reports wait on the phone, oldest sent first; while 3 wait, the player cannot write a new one.
The queue is a local file of its own, not part of the save (C3 is unchanged).

## 5. Server

- Table `problem_reports`: `report_id` (primary key), `created_at`, `user_id` (references `auth.users`,
  `on delete cascade`, so `delete_account()` removes them), and the fields of §1 (`picture` as `bytea`).
- Row level security on, **no policy**: no client can select, insert, update or delete. Only
  `report_problem` (`security definer`, granted to `authenticated`) writes, and it checks §1, §2 and the limit.
- The limit is `config.report_daily_limit` (5).
- `weekly_maintenance` deletes rows older than 90 days.
- No report, id or picture in an issue, a log or a CI artifact.

## 6. Picture

Taken before the menu opens, on the screen where the player was; the name plate and any pseudo are covered
before it is encoded; the player can remove it.
