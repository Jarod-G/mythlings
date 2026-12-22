# Balance audit (E13-1, run again for E13 #737 on 2026-12-22)

Where the game stands on the current data (4 regions, 36 monsters, Storyteller gear). No data changed.
Pacing targets: E13-2 (#370).

## How it was measured

- `tools/balance/run_audit.gd`: 60 days of the 5, 20 and 45 minute profiles through the real rules
  and fights, one seed. Assumptions: starter team and cells for the whole run, no orders; each day
  new campaign levels, sweeps, Echo, Titan, Well, then replays; resources spent at once (talents,
  levels, stars, gear, relics); a fight costs 1.5 min, a sweep 0.1 min; no Titan rank rewards; the
  shops are not played.
- Win rate = 20 seeds of the team as it stands at its first try of the level.
- Placements that win (#737) = the same team and fight seed on each of the 720 ways to place 5
  monsters on the 6 cells. At 90 % or more (or 10 % or less): "placement does not matter".
- A real player who swaps in captures, moves monsters or farms Guardians does better or differently.

## Red flags

| # | Flag | Evidence |
| --- | --- | --- |
| 1 | Placement is moot on late Guardians | 5 of 8 Guardians are won by 92 to 100 % of the placements (`archipelago_20`, `forest_10`, `forest_20`, `forges_10`, `forges_20`). |
| 2 | Guardians are no wall | Won at the first try with 100 % win rate, except `dunes_20` for the 5 min profile (they were tuned to about 40 % in #372). |
| 3 | Walls on ordinary levels | 0 % at the first try on `forges_02` (16 to 23 defeats; the 45 min profile is stuck from day 15 to 38), `forest_02`, `forest_07` and `forges_17`; the 5 min profile never passes `forges_02`. |
| 4 | Content lasts longer | 4th region cleared on day 51 by the 45 min profile; not in 60 days at 5 and 20 min. |
| 5 | Surplus | Souls pile up (569k held at 45 min), essences and fragments too. Scales and Mist Shards are only spent in shops the audit does not play. |
| 6 | Captures rarely new | 2.6 to 6.6 duplicates a day against 0.18 to 0.25 new monsters; no new legendary in 60 days. |
| 7 | Sweeps are most of the game | 1 234 / 1 739 / 1 800 sweeps against 106 / 665 / 1 620 fights. |
| 8 | Monster outliers | 18 of 36 monsters outside 45-55 % win rate, from 34.6 % to 70.2 % (below). |

## Proposed changes (#737, Jarod chooses)

`enemy_level` of `campaign_levels.csv`. Measured with the 45 min profile's team at its first try
(share of placements that win / first-try win rate with the starter cells); not run through
`check_pacing`.

| # | Level | Change | Now | Expected |
| --- | --- | --- | --- | --- |
| 1 | `archipelago_20` | 29 > 33 | 92 % / 100 % | 59 % / 100 % |
| 2 | `forges_10` | 55 > 59 | 97 % / 100 % | 71 % / 100 % |
| 3 | `forges_20` | 58 > 62 | 96 % / 100 % | 69 % / 100 % |
| 4 | `forges_17` | 57 > 53 | first try 0 % | first try 55 % |
| 5 | `forest_10`, `forest_20` | change the enemy team (back-row or area attackers), not the level | 100 %; +4 levels still 100 / 94 % | to measure |
| 6 | `forest_02`, `forest_07`, `forges_02` | much lower level or weaker team | first try 0 %, still 0 to 5 % at -4 | to measure |

Early Guardians are sharp: +2 levels takes `dunes_10` and `dunes_20` from 100 % to 0 % first-try
win, so leave them.

## Audit tables

### Milestones (first day, - = not in 60 days)

| Milestone | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| first 5-star awakening | - | 51 | 38 |
| first new capture | 8 | 3 | 2 |
| first new common | 17 | 5 | 4 |
| first new epic | 8 | 3 | 4 |
| first new legendary | - | - | - |
| first new rare | 8 | 3 | 2 |
| first team monster at level 30 | 27 | 12 | 9 |
| first team monster at max level | - | - | - |
| mode balanced | 48 | 22 | 15 |
| mode campaign | 1 | 1 | 1 |
| mode echo | 3 | 1 | 1 |
| mode expeditions | 1 | 1 | 1 |
| mode quests | 1 | 1 | 1 |
| mode seasonal_well | 48 | 22 | 15 |
| mode titan | 11 | 5 | 4 |
| mode well | 1 | 1 | 1 |
| region 1 cleared | 11 | 5 | 4 |
| region 2 cleared | 25 | 9 | 7 |
| region 3 cleared | 48 | 22 | 15 |
| region 4 cleared | - | - | 51 |
| Well 10 | - | 4 | 1 |
| Well 20 | - | 10 | 5 |
| Well 50 | - | 25 | 16 |

### State at day 60

| Value | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| rank | 61 | 66 | 70 |
| level | 38.20 | 42.80 | 44.20 |
| stars | 2.40 | 4.60 | 5 |
| relic_plus | 7.20 | 7.70 | 9.50 |
| power | 0.64 | 0.76 | 0.80 |
| well_floor | 0 | 50 | 50 |
| fights | 106 | 665 | 1620 |
| sweeps | 1234 | 1739 | 1800 |
| unused minutes per day | 0.29 | 0.48 | 1.50 |
| new captures per day | 0.18 | 0.25 | 0.22 |
| duplicate captures per day | 2.60 | 4.30 | 6.62 |

### Income and sinks: earned / spent per day (held at the end)

| Currency | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| essences | 26.73 / 15.50 (674) | 139.67 / 56.83 (4970) | 160.67 / 64.17 (5790) |
| fragments | 16.67 / 2.75 (835) | 29.92 / 12.75 (1030) | 44.33 / 17.75 (1595) |
| gold | 2251.53 / 2249.12 (145) | 4608.83 / 4602 (409) | 6197.80 / 6185.23 (754) |
| scales | 38.67 / 0 (2320) | 52.08 / 0 (3125) | 49.17 / 0 (2950) |
| mist_shards | 0 / 0 (0) | 4.10 / 0 (246) | 4.23 / 0 (254) |
| awakening_shards | 3.87 / 1.08 (167) | 4.52 / 4.42 (6) | 4.18 / 3.08 (66) |
| souls | 12865.63 / 9917.85 (176867) | 21840.40 / 17898.78 (236497) | 30901.33 / 21415.47 (569152) |
| cloth | 30.95 / 0 (1857) | 47.23 / 47.02 (13) | 65.52 / 65.35 (10) |
| mist_thread | 0 / 0 (0) | 6.95 / 4.50 (147) | 7.25 / 6.30 (57) |

### Campaign: first try (day, team level, win rate) > day won (defeats)

| Level | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| dunes_01 | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) |
| dunes_02 | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) |
| dunes_03 | d1, L1.20, 100 % > d1 (0) | d1, L1.20, 100 % > d1 (0) | d1, L1.20, 100 % > d1 (0) |
| dunes_04 | d2, L2.40, 100 % > d2 (0) | d1, L1.40, 100 % > d1 (0) | d1, L1.40, 100 % > d1 (0) |
| dunes_05 | d2, L2.60, 100 % > d2 (0) | d1, L1.60, 100 % > d1 (0) | d1, L1.60, 100 % > d1 (0) |
| dunes_06 | d2, L2.80, 100 % > d2 (0) | d1, L2, 100 % > d1 (0) | d1, L2, 100 % > d1 (0) |
| dunes_07 | d3, L3.60, 100 % > d3 (0) | d1, L2.20, 95 % > d1 (0) | d1, L2.20, 95 % > d1 (0) |
| dunes_08 | d3, L3.80, 0 % > d5 (2) | d1, L2.40, 0 % > d3 (2) | d1, L2.40, 0 % > d2 (1) |
| dunes_09 | d5, L10.20, 100 % > d5 (0) | d3, L9.60, 100 % > d3 (0) | d2, L7.40, 100 % > d2 (0) |
| dunes_10 | d5, L10.20, 100 % > d5 (0) | d3, L9.80, 100 % > d3 (0) | d2, L7.60, 100 % > d2 (0) |
| dunes_11 | d6, L11, 100 % > d6 (0) | d3, L9.80, 100 % > d3 (0) | d2, L7.80, 65 % > d2 (0) |
| dunes_12 | d6, L11.20, 100 % > d6 (0) | d3, L10, 100 % > d3 (0) | d2, L8, 0 % > d3 (1) |
| dunes_13 | d6, L11.20, 100 % > d6 (0) | d3, L10.20, 100 % > d3 (0) | d3, L11.40, 100 % > d3 (0) |
| dunes_14 | d7, L12, 100 % > d7 (0) | d3, L10.40, 100 % > d3 (0) | d3, L11.60, 100 % > d3 (0) |
| dunes_15 | d7, L12, 50 % > d7 (0) | d3, L10.40, 0 % > d4 (1) | d3, L11.80, 100 % > d3 (0) |
| dunes_16 | d7, L12.20, 0 % > d9 (2) | d4, L14.40, 100 % > d4 (0) | d3, L11.80, 0 % > d4 (1) |
| dunes_17 | d9, L15.80, 100 % > d9 (0) | d4, L14.40, 100 % > d4 (0) | d4, L16.20, 100 % > d4 (0) |
| dunes_18 | d9, L15.80, 5 % > d10 (1) | d4, L14.60, 0 % > d5 (1) | d4, L16.40, 100 % > d4 (0) |
| dunes_19 | d10, L16.40, 50 % > d10 (0) | d5, L17.40, 100 % > d5 (0) | d4, L16.40, 100 % > d4 (0) |
| dunes_20 | d10, L16.60, 0 % > d11 (1) | d5, L17.40, 100 % > d5 (0) | d4, L16.60, 100 % > d4 (0) |
| archipelago_01 | d11, L17, 100 % > d11 (0) | d5, L17.60, 100 % > d5 (0) | d4, L16.60, 100 % > d4 (0) |
| archipelago_02 | d11, L17, 40 % > d12 (1) | d5, L17.60, 100 % > d5 (0) | d4, L16.80, 100 % > d4 (0) |
| archipelago_03 | d12, L17.80, 100 % > d13 (1) | d5, L17.80, 100 % > d5 (0) | d4, L16.80, 100 % > d4 (0) |
| archipelago_04 | d13, L19, 0 % > d14 (1) | d5, L17.80, 100 % > d5 (0) | d4, L17, 0 % > d5 (1) |
| archipelago_05 | d14, L20.20, 0 % > d16 (2) | d5, L18, 0 % > d7 (2) | d5, L20, 100 % > d5 (0) |
| archipelago_06 | d16, L22.60, 0 % > d17 (1) | d7, L22.20, 100 % > d7 (0) | d5, L20, 0 % > d6 (1) |
| archipelago_07 | d17, L23.40, 0 % > d21 (4) | d7, L22.20, 0 % > d8 (1) | d6, L21.40, 5 % > d7 (1) |
| archipelago_08 | d21, L26.60, 100 % > d21 (0) | d8, L23.80, 100 % > d8 (0) | d7, L23.80, 100 % > d7 (0) |
| archipelago_09 | d21, L26.60, 100 % > d21 (0) | d8, L23.80, 100 % > d8 (0) | d7, L23.80, 100 % > d7 (0) |
| archipelago_10 | d22, L27, 100 % > d22 (0) | d8, L23.80, 100 % > d8 (0) | d7, L23.80, 100 % > d7 (0) |
| archipelago_11 | d22, L27, 100 % > d22 (0) | d8, L23.80, 100 % > d8 (0) | d7, L23.80, 100 % > d7 (0) |
| archipelago_12 | d22, L27, 100 % > d22 (0) | d8, L23.80, 100 % > d8 (0) | d7, L23.80, 100 % > d7 (0) |
| archipelago_13 | d23, L27.20, 100 % > d23 (0) | d8, L23.80, 100 % > d8 (0) | d7, L24, 100 % > d7 (0) |
| archipelago_14 | d23, L27.20, 100 % > d23 (0) | d8, L23.80, 100 % > d8 (0) | d7, L24, 100 % > d7 (0) |
| archipelago_15 | d23, L27.20, 100 % > d23 (0) | d8, L23.80, 100 % > d8 (0) | d7, L24, 100 % > d7 (0) |
| archipelago_16 | d24, L27.40, 100 % > d24 (0) | d8, L23.80, 100 % > d8 (0) | d7, L24, 100 % > d7 (0) |
| archipelago_17 | d24, L27.60, 100 % > d24 (0) | d8, L24, 100 % > d8 (0) | d7, L24, 100 % > d7 (0) |
| archipelago_18 | d24, L27.60, 100 % > d24 (0) | d8, L24, 100 % > d8 (0) | d7, L24, 100 % > d7 (0) |
| archipelago_19 | d25, L27.60, 100 % > d25 (0) | d8, L24, 100 % > d8 (0) | d7, L24, 100 % > d7 (0) |
| archipelago_20 | d25, L27.60, 100 % > d25 (0) | d9, L25, 100 % > d9 (0) | d7, L24, 100 % > d7 (0) |
| forest_01 | d25, L27.60, 100 % > d25 (0) | d9, L25, 100 % > d9 (0) | d7, L24, 100 % > d7 (0) |
| forest_02 | d26, L28, 0 % > d32 (6) | d9, L25, 0 % > d15 (6) | d7, L24, 0 % > d10 (3) |
| forest_03 | d32, L32.20, 100 % > d32 (0) | d15, L31, 100 % > d15 (0) | d10, L29.40, 100 % > d10 (0) |
| forest_04 | d32, L32.20, 100 % > d32 (0) | d15, L31, 100 % > d15 (0) | d10, L29.40, 100 % > d10 (0) |
| forest_05 | d33, L32.20, 0 % > d35 (2) | d15, L31, 5 % > d17 (2) | d10, L29.40, 20 % > d11 (1) |
| forest_06 | d35, L33.20, 100 % > d35 (0) | d17, L32.40, 100 % > d17 (0) | d11, L30.20, 100 % > d11 (0) |
| forest_07 | d35, L33.20, 0 % > d44 (9) | d17, L32.40, 0 % > d21 (4) | d11, L30.20, 0 % > d15 (4) |
| forest_08 | d44, L36.40, 100 % > d44 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_09 | d44, L36.40, 100 % > d44 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_10 | d45, L36.40, 100 % > d45 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_11 | d45, L36.40, 100 % > d45 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_12 | d45, L36.40, 100 % > d45 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_13 | d46, L36.40, 100 % > d46 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_14 | d46, L36.40, 100 % > d46 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_15 | d46, L36.40, 100 % > d46 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_16 | d47, L36.40, 100 % > d47 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_17 | d47, L36.40, 100 % > d47 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_18 | d47, L36.40, 100 % > d47 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_19 | d48, L36.40, 100 % > d48 (0) | d21, L34, 100 % > d21 (0) | d15, L32.20, 100 % > d15 (0) |
| forest_20 | d48, L36.40, 100 % > d48 (0) | d22, L34.20, 100 % > d22 (0) | d15, L32.20, 100 % > d15 (0) |
| forges_01 | d48, L36.40, 100 % > d48 (0) | d22, L34.20, 100 % > d22 (0) | d15, L32.20, 100 % > d15 (0) |
| forges_02 | d49, L36.40, 0 % > never (12) | d22, L34.20, 0 % > d38 (16) | d15, L32.20, 0 % > d38 (23) |
| forges_03 | - | d38, L38.60, 100 % > d38 (0) | d38, L39, 100 % > d38 (0) |
| forges_04 | - | d38, L38.60, 0 % > d44 (6) | d38, L39, 0 % > d41 (3) |
| forges_05 | - | d44, L40, 100 % > d44 (0) | d41, L40, 100 % > d41 (0) |
| forges_06 | - | d44, L40, 5 % > d48 (4) | d41, L40, 35 % > d42 (1) |
| forges_07 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_08 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_09 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_10 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_11 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_12 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_13 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_14 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_15 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_16 | - | d48, L40.80, 100 % > d48 (0) | d42, L40, 100 % > d42 (0) |
| forges_17 | - | d48, L40.80, 0 % > never (13) | d42, L40, 0 % > d51 (9) |
| forges_18 | - | - | d51, L42.40, 100 % > d51 (0) |
| forges_19 | - | - | d51, L42.40, 100 % > d51 (0) |
| forges_20 | - | - | d51, L42.40, 100 % > d51 (0) |

### Well: days lost on a floor

| Floor | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| 11 | - | - | 2 |
| 17 | - | - | 2 |
| 21 | - | - | 2 |
| 43 | - | 5 | 8 |

### Regions: levels lost at the first try (tried)

| Region | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| amber_dunes | 4 (20) | 3 (20) | 3 (20) |
| deep_archipelago | 6 (20) | 2 (20) | 3 (20) |
| forest_lanterns | 3 (20) | 3 (20) | 3 (20) |
| granite_forges | 1 (2) | 4 (17) | 4 (20) |

### Guardians: win rate at the first try / placements that win

| Level | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| dunes_10 | 100 % / 86 % | 100 % / 84 % | 100 % / 57 % |
| dunes_20 | 0 % / 27 % | 100 % / 56 % | 100 % / 47 % |
| archipelago_10 | 100 % / 72 % | 100 % / 73 % | 100 % / 79 % |
| archipelago_20 | 100 % / 94 % (placement does not matter) | 100 % / 94 % (placement does not matter) | 100 % / 92 % (placement does not matter) |
| forest_10 | 100 % / 100 % (placement does not matter) | 100 % / 100 % (placement does not matter) | 100 % / 100 % (placement does not matter) |
| forest_20 | 100 % / 99 % (placement does not matter) | 100 % / 100 % (placement does not matter) | 100 % / 100 % (placement does not matter) |
| forges_10 | - | 100 % / 93 % (placement does not matter) | 100 % / 97 % (placement does not matter) |
| forges_20 | - | - | 100 % / 96 % (placement does not matter) |

## Economy simulator

`check_pacing` on the same data: every profile is on target (days to 95 % power).

```
id,minutes_per_day,days,target_min_days,target_max_days,verdict,power,level,stars,relic_plus
regular,90,103,75,105,on_target,0.968,58.000,4.800,10.000
casual,45,123,120,150,on_target,0.966,57.200,5.000,10.000
light,20,211,190,240,on_target,0.966,57.200,5.000,10.000
```

## Balance report: outliers

Random teams at level 30, no upgrade (`run_report.gd`).

| Monster | Win rate | Impact |
| --- | --- | --- |
| bennu_phoenix | 70.2 % | +23.4 |
| tide_sprite | 64.4 % | +16.5 |
| dvergr_smith | 64.3 % | +16.6 |
| moss_toad | 62.0 % | +13.9 |
| pond_kappa | 61.4 % | +13.4 |
| jorogumo_weaver | 61.0 % | +12.8 |
| surtr_ember | 61.0 % | +12.8 |
| kyubi_kitsune | 58.9 % | +10.2 |
| sleipnir_steed | 57.7 % | +9.0 |
| yuki_onna | 41.6 % | -9.6 |
| ember_fox | 40.7 % | -11.0 |
| fafnir_wyrm | 40.5 % | -11.0 |
| draugr_warrior | 39.3 % | -12.5 |
| lantern_wisp | 38.6 % | -13.4 |
| tornit_giant | 37.8 % | -14.3 |
| stone_komainu | 37.3 % | -14.7 |
| reef_hippocamp | 37.1 % | -14.8 |
| zmey_gorynych | 34.6 % | -17.7 |

## After tuning (E13-3, E13-4)

`level_gold_growth` 1.136 (#371) and campaign enemy levels from level 8 (#372); same audit, one seed. First day reached:

| Milestone | Target 45 min | Before (45 / 20 / 5 min) | After (45 / 20 / 5 min) |
| --- | --- | --- | --- |
| region 1 cleared (opens the Titan) | 3 | 3 / 3 / 8 | 4 / 5 / 11 |
| region 2 cleared | 6 | 5 / 6 / 17 | 6 / 9 / 26 |
| Well 20 | 6 | 2 / 10 / - | 3 / 10 / - |
| Well 50 | 30 | 10 / 16 / - | 11 / 19 / - |

Economy simulator: 93 / 141 / 226 days to 95 % power (targets 75-105 / 120-150 / 210-240). Campaign: a
first defeat costs one day, at levels 8, 11, 17, 24 and 27 for the 45 min profile. Still open: Well floors
(too fast, flag 1), the other flags of the audit (#391-#393).

## Well floor levels (E13-11, #419)

`tools/balance/run_well.gd` searches the enemy level of floors 20 and 50 (straight lines from floor 5, floors 1-5 unchanged) so the 45 min profile clears them on the pacing days. Only `enemy_level` of `well_floors.csv` changed.

| Milestone | Target 45 min | Before (45 / 20 min) | After (45 / 20 min) |
| --- | --- | --- | --- |
| Well 20 | 6 | 3 / 10 | 6 / 10 |
| Well 50 | 30 | 11 / 19 | 30 / 31 |

Floor 20 is level 26, floor 50 level 30. `check_pacing` stays `on_target` on all three profiles.

## Region 4, Granite Forges (E15-4, #387)

Economy simulator with region 4 (20 levels, enemy level 52 to 58, 118-137 gold and 298-364 Souls per first win): regular 103, casual 121, light 192 days (targets 75-105 / 120-150 / 190-240, #387). With 850-1030 Souls light was 175 days; enemy levels above 52 at the start push regular over 105.

## Storyteller gear pacing (E16-8, #594)

The economy simulator now crafts, fuses and forges through the real rules (`GearSimulation`): one model per slot, the lowest slot rises first, gear takes the gold before relics. Assumed incomes (not played by the simulator): 5 quests and 3 Echo attempts a day, 10 Well floors the first day then 1 a day, a weekly top 25 % Titan rank. `check_pacing` runs with and without gear.

| 45 min profile | Target | Before (#593 data) | After |
| --- | --- | --- | --- |
| Monster power target, without gear | 120-150 days | 121 | 121 |
| Monster power target, with gear | 120-150 days | 137 | 123 |
| First Rare | session 1 | day 2 | day 1 |
| First Épique | week 1 | day 7 | day 5 |
| First Légendaire | ~month 1 | day 21 | day 17 |
| First Mythique | ~day 60 (human) | day 83 | day 58 |
| All five Mythique +10 | 3-4 months | day 197 | day 144 |

Changes: Echo 2 Mist Thread per attempt; recipes 300 gold, 18 Cloth (was 400, 8); forge Cloth doubled; first Common collection reward 25 Cloth (was 5). The last line is over its target: Mythic at day 60 and Mythic +10 at day 120 do not fit together with steady incomes. Enemy levels unchanged (human: gear is a reward).
