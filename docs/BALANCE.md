# Balance audit (E13-1)

Where the game stands on the current data, before any tuning. No data changed. Pacing targets:
E13-2 (#370).

## How it was measured

- `tools/balance/run_audit.gd`: 60 days of the 5, 20 and 45 minute profiles through the real rules
  and fights, one seed. Assumptions: starter team and cells for the whole run, no orders; each day
  new campaign levels, sweeps, Echo, Titan, Well, then replays; resources spent at once (talents,
  levels, stars, relics); a fight costs 1.5 min, a sweep 0.1 min; no Titan rank rewards.
- Win rate = 20 seeds of the team as it stands at its first try of the level.
- A real player who swaps in captures, moves monsters or farms Guardians does better or differently.

## Red flags

| # | Flag | Evidence |
| --- | --- | --- |
| 1 | Content runs out | Both regions cleared on day 5 (45 min), 6 (20 min), 17 (5 min); Well 50 on day 10 (45 min) and 16 (20 min). |
| 2 | Hardly any wall | Almost every level is won at the first try; the few defeats are cleared the next day. Well: only floor 43 holds the 45 min profile 5 days (floor 25: 1); the 20 min one never loses. |
| 3 | Casual and light too fast (#150) | Economy simulator: 95 % power in 92 days at 45 min (target 120-150), 129 at 20 min (target 210-240). |
| 4 | Dead currencies | Scales, Mist Shards and Awakening Shards are earned and have no sink. |
| 5 | Surplus resources | At day 60 the 45 min profile holds 51k gold (relics maxed); essences pile up for every profile (talents are a one-off sink), and fragments too (1 400 held). |
| 6 | Sweeps are the game | 1 464 / 1 764 / 1 800 sweeps against 87 / 663 / 1 620 fights. A 5 min player gets about 1.5 fights a day after them and never reaches the Well. |
| 7 | Modes that never open | Balanced Titan and seasonal Well need chapter 3; there are 2. |
| 8 | Legendaries out of reach | No new legendary in 60 days: only Guardians drop them, and replays rarely target one. |
| 9 | Captures rarely new | 4 to 6 duplicates a day against 0.07 to 0.17 new monsters. |
| 10 | Max level not reachable | The weekly cap is 46 after 60 days; the 45 min profile sits on it. |
| 11 | Monster outliers | 13 of 24 monsters outside 45-55 % win rate, from 40.7 % to 70.6 % (below). |

## Audit tables

### Milestones (first day, - = not in 60 days)

| Milestone | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| first 5-star awakening | - | - | 48 |
| first new capture | 6 | 2 | 2 |
| first new common | 9 | 3 | 3 |
| first new epic | 6 | 2 | 2 |
| first new legendary | - | - | - |
| first new rare | 6 | 2 | 2 |
| first team monster at level 30 | 20 | 11 | 8 |
| first team monster at max level | - | - | - |
| mode balanced | - | - | - |
| mode campaign | 1 | 1 | 1 |
| mode echo | 3 | 1 | 1 |
| mode expeditions | 1 | 1 | 1 |
| mode quests | 1 | 1 | 1 |
| mode seasonal_well | - | - | - |
| mode titan | 8 | 3 | 3 |
| mode well | 1 | 1 | 1 |
| region 1 cleared | 8 | 3 | 3 |
| region 2 cleared | 17 | 6 | 5 |
| Well 10 | - | 8 | 1 |
| Well 20 | - | 10 | 2 |
| Well 50 | - | 16 | 10 |

### State at day 60

| Value | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| rank | 59 | 65 | 69 |
| level | 40.20 | 45.20 | 46 |
| stars | 2.60 | 4 | 5 |
| relic_plus | 5.10 | 9.50 | 10 |
| power | 0.65 | 0.78 | 0.83 |
| well_floor | 0 | 50 | 50 |
| fights | 87 | 663 | 1620 |
| sweeps | 1464 | 1764 | 1800 |
| unused minutes per day | 0.39 | 0.48 | 1.50 |
| new captures per day | 0.07 | 0.17 | 0.13 |
| duplicate captures per day | 4.63 | 4.25 | 6.23 |

### Income and sinks: earned / spent per day (held at the end)

| Currency | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| essences | 27.80 / 15.50 (738) | 125.47 / 45.83 (4778) | 128.33 / 64.17 (3850) |
| fragments | 25.33 / 4.50 (1250) | 27.42 / 11.67 (945) | 44.17 / 20.83 (1400) |
| gold | 1750 / 1737.97 (722) | 4013.07 / 3971.42 (2499) | 5293.07 / 4438.33 (51284) |
| scales | 35.50 / 0 (2130) | 43.17 / 0 (2590) | 43.75 / 0 (2625) |
| mist_shards | 0 / 0 (0) | 3.97 / 0 (238) | 4.10 / 0 (246) |
| awakening_shards | 3.55 / 0 (213) | 3.67 / 0 (220) | 3.68 / 0 (221) |

### Campaign: first try (day, team level, win rate) > day won (defeats)

| Level | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| dunes_01 | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) |
| dunes_02 | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) |
| dunes_03 | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) |
| dunes_04 | d2, L2, 100 % > d2 (0) | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) |
| dunes_05 | d2, L2.80, 100 % > d2 (0) | d1, L1, 100 % > d1 (0) | d1, L1, 100 % > d1 (0) |
| dunes_06 | d2, L3, 100 % > d2 (0) | d1, L2, 100 % > d1 (0) | d1, L2, 100 % > d1 (0) |
| dunes_07 | d3, L4, 100 % > d3 (0) | d1, L2, 95 % > d1 (0) | d1, L2, 95 % > d1 (0) |
| dunes_08 | d3, L4, 100 % > d3 (0) | d1, L2, 0 % > d2 (1) | d1, L2, 0 % > d2 (1) |
| dunes_09 | d3, L4, 100 % > d3 (0) | d2, L7.60, 100 % > d2 (0) | d2, L8, 100 % > d2 (0) |
| dunes_10 | d4, L5.60, 100 % > d4 (0) | d2, L7.80, 100 % > d2 (0) | d2, L8, 100 % > d2 (0) |
| dunes_11 | d4, L5.80, 100 % > d4 (0) | d2, L8, 100 % > d2 (0) | d2, L8, 100 % > d2 (0) |
| dunes_12 | d4, L6, 65 % > d5 (1) | d2, L8, 100 % > d2 (0) | d2, L8, 100 % > d2 (0) |
| dunes_13 | d5, L7, 100 % > d5 (0) | d2, L8.20, 100 % > d2 (0) | d2, L8.20, 100 % > d2 (0) |
| dunes_14 | d5, L7.40, 100 % > d5 (0) | d2, L8.40, 100 % > d2 (0) | d2, L8.40, 100 % > d2 (0) |
| dunes_15 | d6, L8.80, 35 % > d7 (1) | d2, L8.60, 25 % > d3 (1) | d2, L8.60, 35 % > d3 (1) |
| dunes_16 | d7, L13.80, 100 % > d7 (0) | d3, L14.20, 100 % > d3 (0) | d3, L15, 100 % > d3 (0) |
| dunes_17 | d7, L14, 100 % > d7 (0) | d3, L14.20, 100 % > d3 (0) | d3, L15.20, 100 % > d3 (0) |
| dunes_18 | d8, L15, 100 % > d8 (0) | d3, L14.40, 100 % > d3 (0) | d3, L15.20, 100 % > d3 (0) |
| dunes_19 | d8, L15.20, 100 % > d8 (0) | d3, L14.60, 100 % > d3 (0) | d3, L15.40, 100 % > d3 (0) |
| dunes_20 | d8, L15.40, 100 % > d8 (0) | d3, L14.60, 100 % > d3 (0) | d3, L15.60, 100 % > d3 (0) |
| archipelago_01 | d9, L16.40, 100 % > d9 (0) | d3, L14.80, 100 % > d3 (0) | d3, L15.60, 100 % > d3 (0) |
| archipelago_02 | d9, L16.60, 100 % > d9 (0) | d3, L15, 100 % > d3 (0) | d3, L15.80, 100 % > d3 (0) |
| archipelago_03 | d9, L16.60, 100 % > d9 (0) | d3, L15.20, 100 % > d3 (0) | d3, L16, 100 % > d3 (0) |
| archipelago_04 | d10, L17.80, 100 % > d10 (0) | d3, L15.20, 100 % > d3 (0) | d3, L16, 100 % > d3 (0) |
| archipelago_05 | d10, L17.80, 100 % > d10 (0) | d3, L15.40, 100 % > d3 (0) | d3, L16.20, 100 % > d3 (0) |
| archipelago_06 | d10, L18, 100 % > d10 (0) | d3, L15.60, 0 % > d4 (1) | d3, L16.40, 100 % > d3 (0) |
| archipelago_07 | d11, L18.80, 0 % > d12 (1) | d4, L18.60, 0 % > d5 (1) | d3, L16.40, 0 % > d4 (1) |
| archipelago_08 | d12, L21.40, 100 % > d12 (0) | d5, L21.80, 100 % > d5 (0) | d4, L21, 100 % > d4 (0) |
| archipelago_09 | d12, L21.60, 100 % > d12 (0) | d5, L21.80, 100 % > d5 (0) | d4, L21, 100 % > d4 (0) |
| archipelago_10 | d13, L22.20, 100 % > d13 (0) | d5, L21.80, 100 % > d5 (0) | d4, L21, 100 % > d4 (0) |
| archipelago_11 | d13, L22.20, 100 % > d13 (0) | d5, L22, 100 % > d5 (0) | d4, L21, 100 % > d4 (0) |
| archipelago_12 | d13, L22.40, 100 % > d13 (0) | d5, L22, 100 % > d5 (0) | d4, L21, 100 % > d4 (0) |
| archipelago_13 | d14, L23, 100 % > d14 (0) | d5, L22, 100 % > d5 (0) | d4, L21, 100 % > d4 (0) |
| archipelago_14 | d14, L23, 80 % > d14 (0) | d5, L22, 100 % > d5 (0) | d4, L21, 100 % > d4 (0) |
| archipelago_15 | d14, L23.20, 100 % > d14 (0) | d5, L22.40, 100 % > d5 (0) | d4, L21, 100 % > d4 (0) |
| archipelago_16 | d15, L23.60, 100 % > d15 (0) | d5, L22.40, 100 % > d5 (0) | d4, L21.20, 100 % > d4 (0) |
| archipelago_17 | d15, L23.80, 100 % > d15 (0) | d5, L22.60, 100 % > d5 (0) | d4, L21.20, 100 % > d4 (0) |
| archipelago_18 | d15, L23.80, 100 % > d15 (0) | d5, L22.60, 100 % > d5 (0) | d4, L21.40, 100 % > d4 (0) |
| archipelago_19 | d16, L24.40, 100 % > d16 (0) | d5, L22.80, 100 % > d5 (0) | d4, L21.40, 100 % > d4 (0) |
| archipelago_20 | d16, L24.40, 0 % > d17 (1) | d6, L23, 100 % > d6 (0) | d4, L21.40, 0 % > d5 (1) |

### Well: days lost on a floor

| Floor | 5 min | 20 min | 45 min |
| --- | --- | --- | --- |
| 25 | - | - | 1 |
| 43 | - | - | 5 |

## Economy simulator (#151)

Its own profiles (`sim_profiles.csv`: 90, 45, 20 min), up to 95 % of max power.

```
id,minutes_per_day,days,target_min_days,target_max_days,verdict,power,level,stars,relic_plus
regular,90,92,75,105,on_target,0.976,58.000,5.000,10.000
casual,45,92,120,150,faster,1.000,60.000,5.000,10.000
light,20,129,210,240,faster,1.000,60.000,5.000,10.000
```

## Balance report (#132)

Random teams at level 30, no upgrade; outliers only.

```
monster_id,games,win_rate,impact,boss_damage,outlier
bennu_phoenix,834,0.7056,0.2598,8405.4,true
dvergr_smith,802,0.6228,0.1536,5898.4,true
tide_sprite,822,0.6137,0.1432,7489.2,true
moss_toad,814,0.6001,0.1257,9341.0,true
stribog_gust,820,0.5768,0.0966,11395.7,true
granite_ram,882,0.5646,0.0829,3754.6,true
tornit_giant,780,0.4481,-0.0645,11119.2,true
draugr_warrior,850,0.4376,-0.0792,14017.1,true
abyss_scylla,820,0.4366,-0.0798,17668.9,true
reef_hippocamp,770,0.4110,-0.1102,15327.3,true
fafnir_wyrm,834,0.4101,-0.1136,13411.5,true
lantern_wisp,848,0.4092,-0.1152,15539.9,true
zmey_gorynych,860,0.4070,-0.1185,13382.9,true
```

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
