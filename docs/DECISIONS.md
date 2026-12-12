# Decisions log

Every design decision that `docs/GDD.md` does not state, in one place, so agents don't have to dig through GitHub. One line per decision, newest area last. Source = where it was decided.

**Rule:** a PR that takes a decision (human, reviewer, or "Decisions taken") adds its line here in the same PR. A decision that changes an earlier one replaces that line and says so.

## Process and project

| Decision | Source |
| --- | --- |
| Player-facing French text only in `data/i18n/strings.csv` (`key,fr`); code uses keys. Fallback locale `fr`. | Human, #60, #73 |
| An `agent:any` story may edit the other agent's folders, only the files it needs. | Human, #60 |
| `strings.csv`: keys grouped in blocks by `<area>.<id>`; a new block goes in alphabetical order within its area, never appended at the end by default (fewer rebase conflicts). | Human |
| A purely additive contract change (optional keys, ignorable events, older versions valid) can be merged by a reviewer alone after checking the consumer side. | Human |
| Both reviewers review and merge every PR, whoever gets there first (other team's first), and answer any `question:human`; own-login PRs get an `Approved` comment instead of a GitHub review. Two Opus reviewers (#97); this replaces their one-team split. | Human |
| Speed mode: agents decide small details, list them under "Decisions taken". WIP limit 3 open PRs, no stacked branches. | Human, #87 |

## Tools

| Decision | Source |
| --- | --- |
| Mass simulator: JSON spec of matchups and seeds in, one CSV row per fight out; it stops at the first invalid fight and leaves no file. | #21 |
| Simulator damage per monster = HP + shields removed from others, overkill excluded (same rule as the boss score). | #21 |
| Balance report: random teams of 5 at level 30 with no upgrade, front row by role, each matchup played from both sides, a time-out counts half; impact = win rate with minus without; boss damage per fight against every boss. The command lives in `tools/balance/`. | #29 |
| Economy simulator: team of five commons, 19 on the bench, 1.5 min per fight, targets 75-105, 120-150 and 210-240 days; power = team budget without kits over fully upgraded, talents excluded; captures at their expected rate. | #30 |
| Team search: genetic search of monsters, cells and orders at level 30, fixed fight seed, scored on boss damage, for every Titan and affix. It runs on the core engine (the E9-1 simulator wraps it but takes no affix). Balance finding in #193. | #48 |

## Local save

| Decision | Source |
| --- | --- |
| The save is `user://save.dat`, with `.tmp` (write in progress) and `.bak` (previous save) beside it; load takes the first valid one in the order save, temporary, backup. | #31 |
| The encryption key ships in the app: it only stops casual editing. It is not tied to the device, so a restored phone backup keeps working. | #31 |
| An unreadable save with no valid copy starts a new game; the damaged file is kept as `.corrupt`. | #31 |
| A save from a newer game, in any of the three files, blocks loading and nothing is written. | #31 |
| The file is written synchronously after every `PlayerState.changed`. | #31 |

## Expeditions

| Decision | Source |
| --- | --- |
| Gains show in a panel on opening and on resume to Home; "Récupérer" (or Android back) credits exactly what is shown, saved in one write. | #32 |
| Time marks are multiples of the unit duration in Unix time; every collection restarts the clock, even with nothing due, so a monster benched later gets no back pay. | #32 |
| The monsters on the bench at collection time are paid for the whole absence. | #32 |

## Time and resets

| Decision | Source |
| --- | --- |
| Daily reset 04:00 Europe/Paris; weekly reset Monday 04:00 Europe/Paris (time zone + local hour, DST-aware). | Human, #6 |
| A "day" in the game is the game day starting at 04:00 Europe/Paris, not the calendar date. | Review of C3, #69 |
| Weeks since launch are counted at the weekly reset, from the launch date in the server config; the core takes the count as input. | #86 |

## Combat

| Decision | Source |
| --- | --- |
| Back-row protection is per column: protected while the front cell of its column is occupied. | Human, #8 |
| "Closest" = column difference + 1 if the target is in the back row; ties → lowest column index. | Human, #8 |
| Areas: `line` = target's row, `column` = target's column, `cross` = target + 4 neighbours, `adjacent` = target + left/right. | Human, #8 |
| Stalker default target: lowest-HP back-row enemy, else lowest-HP front-row enemy; HP ties → lowest column. | Human, #8; #80 |
| Light and Mist both have the advantage over each other (+25 % each way). | Human, #10 |
| Damage = ATK × 300 / (300 + DEF) × type multiplier, minimum 1. | Human, #9 |
| Action gauge: 0.1 s ticks, 100 points per second of SPD; ties by gauge, then SPD, then seeded rank. | #85 |
| An ultimate fires as soon as energy is full (unless an order holds it), before the next action. | #85 |
| No ranged roles yet: every non-Stalker uses the melee targeting rule. | #85 |
| Boss score = HP + shield actually removed from enemies (no overkill). | #85 |
| Level scaling: +5 % of level-1 HP, ATK and DEF per level above 1, SPD fixed, same for enemies (`stat_growth_per_level`). | #85 |
| Awakening and relics enter a fight through C1 input version 2 (`stars`, `relics`, C3 format, player monsters only); version 1 inputs stay valid and the log is unchanged. | #24 |
| The core applies a unit's stars and relics when it builds the fight; a version 2 input without them gives the same log as version 1. | #24 |
| Talents enter a fight through C1 input version 3 (`talents`, C3 format, player monsters only); a wrong id is an invalid input; the log is unchanged, start effects of talents use cause / reason `passive`. | #62 |
| C1 input version 4: `affix` (boss mode) and `phase` events for Titans; causes `affix` and `phase`; the log version stays 1. | #45 |
| Talent unit bonuses add to the lineage ones; start order is lineage shields and energy, then talent ones, then start passives. A Colossus recharge refills the lineage shield only; a lifesteal heal has cause `passive` unless the lineage also steals life. | #62 |
| Order `closest` = the unit's default rule. `weakest` / `back_row` / `support` ties → closest. Orders also aim enemy-side ultimates. | #89 |
| `boss_below_50` fires at once when the other side has no boss; a KO boss counts as below. `ally_below_30` counts living allies, caster included. Triggers are checked live, strict "below". | #89 |
| Effect power: damage, heal, shield = caster ATK × `value`; a drain's `value` is energy points. | #90 |
| Passives trigger at fight start (`start`) or on each basic attack of their owner (`attack`). | #90 |
| Enemy areas centre on the aimed cell; ally areas on the caster, except `single` = ally with the lowest HP share. | #90 |
| Shields stack with no cap and never expire. Stun: no gauge gain, no action, no ultimate; gauge and energy kept. | #90 |
| Taunt draws basic attacks and ultimate aim from enemies that can reach the taunter, and beats the unit's target order. | #90 |
| Reapplying a status only refreshes it if it then lasts longer; durations rounded to whole ticks. | #90 |
| One `hit_taken` energy gain per damaged unit per action; drains apply after it. | #90 |
| Start-of-fight passives resolve fastest owner first. | #90 |
| Lineage synergies: both sides get them; the 4 bonus adds to the 2 bonus; each applies to the members of the lineage, counted at fight start. | Reviewer, #61 |
| Beasts: each Beast gets +8 % ATK per living Beast, capped at +30 %; at 4 they attack the last Beast's target while they can reach it (a taunt still wins). | Reviewer, #61 |
| Colossi recharge: at half the time limit the shield is refilled to its start amount. Hollows at 4: −10 % enemy heals per living Hollow, capped at −30 %. | Reviewer, #61 |
| Spirits and Dracs: a cancelled hit gives no energy; crowd control = stun; "next ultimate costs −25 %" = the first ultimate of the fight. | Reviewer, #61 |
| Lineage start shields and energy come before start passives. Lifesteal counts HP + shield removed. Overheal becomes shield one for one, for heals cast by Sylphs. | #61 |

## Progression and economy

| Decision | Source |
| --- | --- |
| XP per level = 100 × 1.12^n; gold per level = 20 × 1.136^n (was 1.12^n, retuned on #371 so that the three profiles reach 95 % power on target). Level-ups are paid by the player (XP + gold), never automatic. | Human, #22; #86; #371 |
| A new player starts with no resources. `economy.csv` holds only values the GDD states (the sample `starting_gold` and gem entries are gone). To revisit with the economy simulator (E9-3). | #25; Reviewer, #96 |
| Credits and spends refuse amounts <= 0 and unknown ids; a spend above the balance changes nothing. | #25 |
| Storyteller XP = team XP earned on each win + quest rewards; XP from expeditions or fragments gives none. Rank r needs 200 × 1.10^r. | Human, #22; #86 |
| Max monster level = min(weekly cap, 10 + rank). The rank cap is a safety net, kept as is. | Human, #22 |
| Win XP counts for the Storyteller even for a monster at its level cap. | #86 |
| Capture: the Thread of Fate counts the current win (30th / 75th / 200th / 600th win captures for sure); any capture resets it; owned monsters keep rolling. | #91 |
| A legendary outside a Guardian neither rolls nor moves its thread. | #91 |
| A new monster starts at level 1, 0 XP, 0 stars. | #91 |
| Duplicate fragments: common 5, rare 10, epic 25, legendary 50. | Reviewer, #23 |
| The 6 prototype monsters (stats, rarities, lineages, kits and kit values in `monsters.csv`, `skill_effects.csv`, `kit_values.csv`) are accepted as a first pass, not as balance targets: the simulators (E9-1, E9-3) retune them. Kit values live outside the C2 columns, in `kit_values.csv`. | Reviewer, #13 |
| MVP roster (#106): 24 monsters, 4 per triangle element; `lantern_wisp` moves from Light to Sylve, Light and Mist monsters come with the launch roster. One common, rare, epic and legendary per element. Stats, kits and kit values are first-pass values that the balance report (#29) and the simulators retune. | Reviewer, #26 |
| Playable Hollow-lineage monsters in the MVP (Scylla, Draugr, Likho, Tupilaq) keep their non-Mist elements. "Hollows are Mist" applies to the Hollow versions of V2, not to the Hollow lineage (GDD §4 clarified). | Human, #26 |
| Awakening raises HP, ATK and DEF (not SPD) by a total share per star; relics raise HP, ATK, DEF or SPD, add up on one stat, and multiply with awakening. Bonuses apply to the stats at the monster's level. | #24 |
| A relic is forged at +0 in an empty slot; both slots may share a stat. | #24 |
| Awakening and relic values accepted as proposed: fragments 10/20/40/70/110, element essences 20/40/80/140/220, +5 to +25 % HP/ATK/DEF; forge 500 gold, upgrade 200 × 1.35^n gold; HP/ATK/DEF +5 % then +1.5 % per plus, SPD +2 % then +0.5 % per plus. Tunable in data. | Reviewer, #24 |
| A relic can be re-forged to another stat: it keeps its upgrade level (even at +10), costs the forge price again, with no refund. Re-forging to the same stat is refused. | Reviewer, #24; #98 |
| Awakening shards replace missing fragments automatically (held fragments first), 1 shard = 1 fragment, at most 5 / 10 / 20 / 35 / 55 fragments per star (half a step), so fragments stay needed. In data, retune with #371. | #393 |
| Talents, accepted as proposed (tunable in data): 3 options per role and tier (not per monster); tiers unlock at level 10 / 25 / 40 for 30 / 80 / 160 essences of the monster's element; a choice can be changed by paying the tier again, no refund. | Reviewer, #62 |
| Stat talents add up on one stat and apply on top of level, awakening and relics; talent texts are keyed by effect (`talent.<effect>.name`). | #62 |
| Expeditions, flat in M2 (tunable in data): each bench monster brings back 20 XP for itself, 10 gold and 1 essence of its element per 2 h; every bench monster goes, no slot limit; capped at `expedition_max_hours`; units counted on fixed time marks (gain = floor(now / unit) − floor(start / unit), start = last collection, at most `expedition_max_hours` ago), so frequent collections lose nothing (Reviewer, #32 follow-up). Scaling with progress or monster level is left to the balance report (#29) and the economy simulator (E9-3). | Reviewer, #32 |
| C3 version 2 stores the best stars per campaign level, the sweeps used on one game day, and the highest Well floor cleared; a version 1 save migrates with empty progress. | #27 |
| C3 version 3 stores the Echo attempts and best score of one game day, and the Titan week, attempts, best score and attempt stock; a version 2 save migrates with them empty. | #44 |
| C3 version 4 adds a Balanced Titan section and, in both, the damage tiers paid this week and the last week whose rank reward was paid; a version 3 save migrates with them empty. | #45 |
| C3 version 5 adds `legends`: the monsters exhausted for one Titan week (2 per leaderboard) and the week of the first top 100 entry; a version 4 save migrates with them empty. | #46, #189 |
| C3 version 6 adds `profile_snapshot` (team ids, power, date) for the profile screen; a version 5 save migrates with it empty. | #274 |

## Pacing targets

Human decision on #370 (rules 1 to 5 accepted, region pace set by the human; the day numbers are the agent's scaling of it). They are what #371 / #372 tune to; the audit (`docs/BALANCE.md`) measures the gap. Days are counted from the first launch; 4 regions assumed, more come later at the same pace.

| Milestone | 90 min/day | 45 min | 20 min |
| --- | --- | --- | --- |
| first new capture | 1 | 1 | 1 |
| region 1 cleared (opens the Titan) | 2 | 3 | 6 |
| region 2 cleared | 4 | 6 | 12 |
| region 3 cleared (opens Balanced Titan, seasonal Well) | 6 | 9 | 18 |
| region 4 cleared | 8 | 12 | 24 |
| Well 20 | 4 | 6 | 12 |
| Well 50 | 20 | 30 | 60 |
| first new epic | 3-5 | 4-7 | 7-12 |
| first new legendary | 8-14 | 12-20 | 25-40 |
| team monster at level 30 | 8 | 12 | 24 |
| first 5-star | 20 | 30 | 60 |
| 95 % of max power (GDD §6, unchanged) | 75-105 | 120-150 | 210-240 |

| Decision | Source |
| --- | --- |
| Regions are short, about 3 days each at 45 min (region 4 cleared by day 12 at most), because 20+ regions will follow. | Human, #370 |
| First session: 5+ level-ups, 1 new monster, 8+ levels cleared. Every session gives at least one permanent gain (level, star, relic, talent, capture, new level or floor). | Human, #370 |
| A first defeat every 5 to 8 new levels, never blocking more than 2 days (3 at 20 min). | Human, #370 |
| After day 14 no currency piles up above 7 days of its income; sweeps give at most half of the day's XP and gold. | Human, #370 |
| A new monster about once a week in month 1. The 5 min/day profile has no day target, only the two rules above. No pay-to-win, no streak penalty. | Human, #370 |

## Score upload

| Decision | Source |
| --- | --- |
| `game_version` is `application/config/version` of `project.godot`, 0.1.0. | #207 |
| Waiting scores are tried again every 30 s (backoff permitting), which covers the network coming back; launch, resume and a new score skip the backoff. | #207 |
| "Mettez le jeu à jour pour envoyer vos scores." shows on Home until another tab is opened. | #207 |

## Campaign

| Decision | Source |
| --- | --- |
| A region is a chapter. M2 has Amber Dunes then Deep Archipelago, 20 levels each, opened one after the other; a chapter is finished when its last level is won. Levels 10 and 20 are Guardian levels. | #27 |
| Region 3 `forest_lanterns` (Forêt des Mille Lanternes): 20 levels, Guardians 10 and 20, opens after region 2. Six yōkai, one per element (Kappa, Jorōgumo, Tengu, Oni, Yuki-onna, Kitsune à neuf queues, the legendary, on level 20 only); hidden link Tengu + Oni. | #384 |
| Region 3 rewards start at 92 gold / 128 XP and rise by 1 and 2 per level; enemy level 37 for the whole region (the tuning command suggests about 44, but above 40 the economy simulator runs faster than the 20 and 45 min targets). Retune with #371. | #384 |
| The Titan rotation is per element, not per region: no Titan data for region 3. Balanced Titan and seasonal Well now open for a player who clears three regions. | #384 |
| The six yōkai keep their placeholder until the sprites of #385 (listed in `PENDING_ART` of `test_palette_quantizer.gd`; remove the list then). | #384 |
| Accepted as proposed, tunable in data: 2 stars with at most 1 KO, 3 stars with none; the Dunes give Flame, Sylve and Rock, the Archipelago Tide, Storm and Frost; a win gives the level gold, the level XP to each team monster (the team XP for the Storyteller) and one capture roll per listed monster; no fragments or relic drops until E9-3. | #27; Reviewer, #140 |
| Starter team: on first launch the player gets five commons at level 1 (Ember Fox, Granite Ram, Reef Hippocamp, Moss Toad, Tupilaq). Monsters, not resources, so #25 still holds. | Reviewer, #140 |
| A player who owns no monster gets the starter team of `starter_team.csv` at level 1 as the saved team. | #140, #145 |
| A sweep gives exactly what a win gives, to the saved team. A defeat gives nothing. | #27 |
| The outcome of a fight is applied as soon as it is simulated, before the replay, as one change (`PlayerState.batch`), so leaving the replay changes nothing. The game day of a sweep is an input of the core. | #27 |

## Campaign screen

| Decision | Source |
| --- | --- |
| "Play" opens the campaign map on the region of the next level (first not won, else the last), centred on that node (#323); no panel opens until a node is tapped (human, replaces the #216 panel). The tutorial's level step points to that node, then to "Combattre" (#338). A player owning no monster still gets the prototype fight until the starter team is granted (#148). | #33 |
| One region at a time, 4 x 5 level grid; stars are drawn, closed levels show a padlock; a tap opens the level panel. | #33 |
| The level placement starts from the saved team and confirming it saves it; a team of fewer than 5 cannot fight. | #33 |
| A sweep is one short tap and lists its gains on the panel; the result screen's "Accueil" goes home, "Modifier l'équipe" and back go to the level's placement. | #33 |
| The game day is computed on the phone (`GameDay`), 04:00 Europe/Paris including the switch days, from the server time (E6-4). | #33, #52 |

## Well

| Decision | Source |
| --- | --- |
| Well enemy levels rise in straight lines (floor 5 to 20 to 50) so the 45 min profile clears floor 20 on day 6 and floor 50 on day 30; floors 1-5 unchanged. | #419 |
| 50 floors, each a placement puzzle: its fight seed is the floor number, so a placement always gives the same result. Reference winning teams (equal level) live in `tests/fixtures/well/`, not in the game data. | #28 |
| A Well win is applied as one change; campaign and Well share `EnemyTeam` for the enemy cells. | #28 |
| Accepted (in data, tunable): every 10th floor has a Guardian, gives 100 x floor gold, floor Mist Shards and one capture roll of its legendary; other floors give nothing; a cleared floor cannot be replayed; the player fights with their own upgrades. | #28; Reviewer, #143 |
| Each won floor is submitted with `attempts` 1 (the Well counts no tries). At launch, a best floor above the server's rank is sent once with the saved team (5 monsters), seed = floor. | #269 |

## Daily Echo

| Decision | Source |
| --- | --- |
| The boss and element come from the game day: one row of `echo_bosses.csv` per day, in order. The fight seed is the day number. The boss stands front centre. | #44 |
| `team_power` = sum of the power budgets without kits at level, stars and relics; talents excluded. An attempt counts once simulated; a day earlier than the last attempt is refused. | #44 |
| Accepted (in data, tunable): 20 essences per attempt whatever the score; bosses level 20, 60000 HP, 220 ATK, 200 DEF, 60 SPD. | #44; Reviewer, #157 |

## Well screen

| Decision | Source |
| --- | --- |
| The Well tab lists floors from 1 at the top, scrolled to the current one; the lock before rank 5 is the greyed tab with its condition. | #34 |
| A floor's placement starts from the saved team and is not saved as the team; fewer than 5 monsters cannot start. | #34 |
| After a cleared floor, the result screen's "Modifier l'équipe" and back return to the Well; after a defeat, to the placement as it was. | #34 |

## Catch-up shop

| Decision | Source |
| --- | --- |
| Scales buy packs (`shop.csv`): 10 fragments of an owned monster for 40, 40 essences of an element for 30, 2 000 gold for 25, 500 Souls for 30; each at most 5 times per ISO week (Monday 04:00 Paris, as the Titan). Values proposed, tunable in data: about a quarter more income than a 45 min player earns, a Scale income of about 250 a week. | #391 | XP pack replaced by a Souls pack at 30 Scales (human, #422).
| C3 version 7 adds `shop` (week and packs bought that week); a version 6 save migrates with it empty. A purchase is one change: price, goods, count. | #391 |
| The shop opens from its Marché card (not from Home); a pack is bought by a long press, the monster or element is chosen on the card. | #391 |

## Hidden links

| Decision | Source |
| --- | --- |
| Six pairs, one per myth. A pair is active when adjacent (same row, next column), on both sides; each of the two starts with a shield of 8 % max HP (cause `link`), after lineage and talent shields. | #63 |
| The lore (`link.<id>.name`, `.lore`) is shown for active links; unlocking is not saved. | #63 |

## Dailies

| Decision | Source |
| --- | --- |
| 5 quests per game day, at most 2 per kind, only ones the owned monsters can do; a day earlier than the drawn one redraws nothing. Progress comes from `Dailies.record_fight`; a finished quest is claimed by hand. | #43 |
| Quests move only when drawn for the current game day. Campaign and Well wins and every Echo attempt count; a sweep counts as a win, with no ultimate and not flawless. | #162 |
| The login calendar is removed, with its rewards (replaces its rules of #43, #35 and #160); quests open at rank 3. The `calendar` save key stays in C3, validated and unused. | Human, #263 |
| Accepted (in data, tunable): 10 scales, 1 shard, 40 Storyteller XP per quest; no other daily reward. | #43; Reviewer, #160 |

## Story

| Decision | Source |
| --- | --- |
| Dialogue lines are placed before or after a campaign level (`dialogues.csv`, text in `strings.csv`); chapters 1 and 2 have scenes at levels 1, 5, 10, 15 and 20. The Tide Titan has no unit yet: it is only told. | #59 |

## Titan

| Decision | Source |
| --- | --- |
| One row of `titans.csv` per ISO week of the game day, in order; the seed is the week number; the boss stands front centre. Unused attempts carry over, also across weeks, up to 6; a day before the last attempt is refused. | #173; Reviewer, #174 |
| Titans start at level 25, 60000 HP, 300 ATK, 250 DEF, tunable in data after playtests. | Reviewer, #174 |

## Dailies screen

| Decision | Source |
| --- | --- |
| Opened by the "Quêtes" button on Home (replaces the card of #35); before rank 3 it is disabled with its condition under it. | #35 |
| Opening or resuming the game draws the day's quests silently, no panel. | #35, #263 |
| A finished quest is claimed with a short tap. | #35 |
| "Tout récupérer" shows from 2 claimable quests, above "Retour"; one line then gives the sums until the screen is left. | #264 |

## Titan phases and affixes

| Decision | Source |
| --- | --- |
| Affixes and phases apply to version 4 boss fights; phase bonuses add to the affix. The affix of a week shifts by one at each full round of Titans, giving all 48 pairs. Regeneration is cut by the team's heal-reduction synergy. | #178 |
| Accepted (in data, tunable): the eight affix values and the phase bonuses (below 66 % ATK +15 %, below 33 % SPD +15 %). | #178; Reviewer, #179 |

## Titan Balanced and rewards

| Decision | Source |
| --- | --- |
| Balanced: every monster at `titan_balanced_level`, no stars or relics, talents kept; its own attempts, best score and rewards. Same boss and affix as Free. Titan fights count in the daily quests. | #45 |
| Damage tiers are paid when the best score of the week reaches them; a rank reward is claimed once per week and mode, after the week, weeks in order; only the best bracket pays. | #45 |
| Titan values accepted as proposed, tunable in data: Balanced level 30; damage tiers 20k/50k/90k/130k for 10/15/20/25 scales and 2/3/5/8 Mist Shards; rank rewards from top 100 (120 scales, 36 shards) down to top 50 % (20, 6). Retune with the economy simulator once the catch-up shop and shard uses exist. | #45; Reviewer, #184 |
| Legend fatigue: only the 2 top damage dealers of a team ranked top 100 are exhausted, i.e. cannot be picked for the next week's Titan in either mode; the first top 100 entry doubles that week's rank Mist Shards. | Reviewer, #189 |
| The core finds the damage dealers by replaying the ranked team on its week (HP and shields removed, ties by unit order); a top 100 claim needs that team. Ranks of both modes the same week add up. Fatigue only applies once the rank is claimed. | #46 |
| Stalkers dominating the Titan best teams (#48 search): no retune before playtests; the telemetry patch (#56) checks it; rerun the search after any Stalker or Titan change. | Reviewer, #193 |

## Boss screen

| Decision | Source |
| --- | --- |
| One tab with an Echo card and a Titan card; after an attempt, back and "edit team" return to the tab (the attempt is spent). The Balanced Titan has no button yet (it opens after chapter 3). | #55 |
| Boss showcase: sprite at 3x on a stage in the boss element (Echo) or one colour per affix (Titan); weakness = the elements that beat it; a locked boss is a dark silhouette with its condition; "Classements" is a trophy button. | #305 |
| Declutter: short labels ("Essais", "Record", "Combattre"), the affix effect unfolds from its name, "Classements" is a small centred button; the level panel says "Fil n / m" and its rewards in two numbers. | #265 |

## Story screen

| Decision | Source |
| --- | --- |
| Lines show when entering the placement of a level not yet won, and after its first win once the fight is left (never over the replay); "Passer" or Android back skips. Swept or already won levels stay quiet. | #168 |

## Glossary

| Decision | Source |
| --- | --- |
| A tap on a named button opens the definition; a tap, Esc or Android back closes it. One sideways row of buttons on the monster sheet (its traits and stats), the team screen (the team traits, hidden links) and the monster screen (progression and currencies). Definitions give no numbers, so data changes never make them wrong. | #215 |

## Home scene

| Decision | Source |
| --- | --- |
| Home currency pills have no "+": the tap on the pill opens its tooltip with "Où en gagner" (human, #579). | #579 |
| The backdrop and the wild monsters are drawn in code (placeholders until the assets); each attack pops "Attaque"; one forest for every region for now. | #243 |
| The chest is a pixel chest drawn in code: closed and still with nothing due; open, glowing, wiggling, with a "!" and the gold on a pill for any gain ("0" if only XP or essences). Counted again every 20 s; a tap opens the expedition panel or says there is nothing; it bounces when coins land. | #243, #271 |
| Home is capped at 30 fps and the loop stops off Home or in the background; `set_reduce_motion` freezes it, the setting itself comes with #242. | #243 |

## Tutorial

| Decision | Source |
| --- | --- |
| Six steps: Home, level panel, placement, fight, result, team tab; one is done by reaching the next screen, the last by opening the Team tab after a result. "Passer" ends the whole guide. | #220 |
| The dimming never blocks a touch; fight, result and tab hints are not dimmed. On the result, the bubble takes its own room above the buttons. | #220 |
| Progress is in `user://tutorial.cfg`, not in PlayerState (C3). A save that already won the first level never sees the steps; the name screen waits for the end of the tutorial. | #220 |
| Grimoire, Well, Echo and Titan show a one-line hint on their first visit once open, until "Compris". | #220 |

## Result screen

| Decision | Source |
| --- | --- |
| One main button: the next level or floor, else "Continuer" (leaves to home, map or Well as before); the map / Well icon shows only beside a next step; "Accueil" is always among the secondary icons and goes straight home (replaces "the map / home icon shows only beside a next step"). A defeat's main button is "Continuer" too (replaces "Modifier l'équipe" as main, #119). | #272, #335 |
| Gains are stars, 76 px icon tiles (the monster's name and currency names are tooltips), a card per capture and the team with XP bars; failed captures are a "Destin x/y" tile. | #272 |
| "Niv +1" marks a monster whose level-up is available: fights never level up by themselves. "Victoire !" replaces "Victoire" everywhere. | #272 |
| The result button that rewatches the fight says "Revoir", not "Rejouer": fights are deterministic, a real retry goes through "Équipe". Its icon is a rewind (two arrows to the left). | Human, #295 |

## Hold buttons

| Decision | Source |
| --- | --- |
| The fill drains in about 0.17 s on release; a 0.2 s flash when full, the action fires at once. | #288 |
| The fill sits under the label: amber on dark buttons, dark brown on light ones (the one with the higher contrast, at least 3:1), with a 2 px parchment front edge; while filling, the label is light with a dark outline. Replaces the translucent white of #288. | #336 |

## Fight screen

| Decision | Source |
| --- | --- |
| Pause shows while the replay runs; "Quitter" goes where back went (placement, or the Well after a cleared floor). Only the Echo and Titan ask again, saying the attempt stays counted (gains are applied when the fight starts). Restart plays the same log from 0:00 at x1. Music goes on. | #337 |
| Scenery drawn in code per place (the two regions, Well, Echo tinted by the boss element, Titan; forest otherwise), saturation and brightness capped. | #291 |
| The scenery is a ground seen at 3/4 from above, no horizon or sky: sand, shallows, flagstones with runes and side mist, light vignette, soft shadow under each unit. It stays still with "reduce motion". | Human, #301 |
| Each ground has its own props, on the sides and between the grids: ruins, skull and cactus (Dunes); sandbanks, coral and a wreck (Archipelago); well mouth, chains and candles (Well); floating crystals and a runic circle in the element color (Echo); broken pillars, ash cracks and a carved glyph (Titan). | Human, #301 |
| The clock shows the elapsed fight time. The boss bar shows for the single enemy of the Echo and the Titan; notches and "Phase n / 3" for the Titan only. | #291 |
| Statuses are 16 px icons (name as tooltip), replacing the status text of #183. | #291 |
| Effects: a trail on basic attacks and an impact in the attacker's element (the target's own without an attacker), a charge with a darkened ring (one at a time) around an ultimate's caster, whose swell stands for the zoom, a KO burst. At most 24 alive. | #299 |
| A 3 px, 0.2 s sideways shake of the two grids on a KO or a hit of at least 20 % of the target's max HP. | #299 |
| Flashes: the whole replay starts at most 3 in any second (changes within 20 ms count as one); beyond that a hit only shakes and attack, ultimate, heal and shield keep their move without brightening. The hit flash peaks at 65 % white. | #299 |
| "Réduire les animations" also removes the particles, trails and darkening, and every brightening of a unit. | #299 |

## Scrollbars and dropdowns

| Decision | Source |
| --- | --- |
| Scrollbars are a 4 px gold-brown grabber without track, visible while the list moves, then gone after 0.6 s with a 0.3 s fade (at once with "reduce motion"). | #341 |
| Dropdowns look like buttons; their list is a rounded panel with 48 px rows, the choice marked by a gold dot. The Grimoire filters no longer size to their longest choice. | #341 |
| The monster sheet keeps the fading scrollbar and scrolls with an 8 px deadzone; a drag starting on a held button drops the hold, so scrolling never confirms an upgrade. | #577 |

## Sideways lists

| Decision | Source |
| --- | --- |
| Sideways lists scroll by dragging (8 px before it counts) or the wheel; the bar is hidden and the engine's edge fade marks the side with more. | #251 |

## Next level

| Decision | Source |
| --- | --- |
| After a campaign win the main button is "Niveau suivant : n", with Revoir, Équipe, Carte and Accueil under it; the lines after a first win play before those of the next level. | #222, #272 |
| After a Well win the result shows "Étage suivant : n" (main button, placement of that floor with the same board), "Revoir" and "Retour" to the Well, without "Modifier l'équipe". The last floor has no next button. | #270 |

## Rewards on the result screen

| Decision | Source |
| --- | --- |
| Gains are the state difference around the fight plus the mode result; a monster never levels up in a fight, so a full XP bar says "Niveau disponible". Fragments of a captured duplicate show on its capture row. | #223 |
| Gains appear one by one at the replay speed, a tap shows all. A defeat of a campaign or Well fight shows a tip; sweeps keep their own panel. | #223, #272 |

## UI kit

| Decision | Source |
| --- | --- |
| Dark fantasy kawaii (`docs/UI.md`): flat rounded boxes replace the Kenney 9-slices (files kept), candle-gold frames; icons are original 12 x 12 masks written at 16 and 24 px; element icons are redrawn by #231. Body font: see #214. | #213 |

## Fonts

| Decision | Source |
| --- | --- |
| Nunito bold with tabular digits for body, buttons and numbers (compared with M PLUS Rounded 1c, wider, and Fredoka, tighter); titles stay Alagard with Nunito for accents; sizes unchanged (13, 16, 32). Pixelify Sans is no longer used. | #214 |

## Catch-up

| Decision | Source |
| --- | --- |
| The Wind of the Ancients uses the Storyteller Rank before the reward; it raises campaign XP and gold (fights and sweeps, so Storyteller XP too) and Well gold, never captures or other currencies. Quests are not raised. | #47 |
| The level discount applies to XP and gold when the level is at least 20 under the weekly cap (the server cap). | #47 |
| The campaign map and the Well show "Vent des Anciens" with its factor when active; the monster screen shows the discounted costs. | #235 |
| Expedition XP and gold are raised too, with the rank and wind at the time the gains are offered. | Reviewer, #234; #241 |

## UI kit v2

| Decision | Source |
| --- | --- |
| Chunky jewel buttons (amethyst primary, sapphire default, moss confirm, crimson danger) with a dark stroke and a 5 px lower edge; outlined text; bronze-trim panels; gold for titles and highlights (replaces the ember orange of #213). The settings window is the sample screen. Colours replaced by palette A (#248); shapes validated by the human. | #232 |

## Palette A

| Decision | Source |
| --- | --- |
| Palette A "Candle and moss" replaces the jewel colours: amber primary, moss default and confirm, rose danger. Light button labels keep a dark stroke of their button colour; dark labels (primary, banner, tabs) have none. Contrast is checked label against stroke. | Human, #246; #248 |

## Placement back button

| Decision | Source |
| --- | --- |
| "Retour" at the top left of the placement does what Android back does, but leaves at once, even with a monster selected. | #252 |

## List rows and buttons

| Decision | Source |
| --- | --- |
| Default buttons, rows and cards are brown insets with a gold trim on hover or selection; green only on confirm buttons and toggles that are on (replaces the sapphire default of #232 / #249). | Human, #250 |

## Placement

| Decision | Source |
| --- | --- |
| The orders panel shows above the grid for the selected monster; a tap on an order keeps the monster selected. | #18 |
| Order details show on a 0.4 s press, which does not change the order; their thresholds are read from `balance.csv`. | #18 |
| Orders are not part of the placement undo history, and stay on a monster sent back to the bench. | #18 |

## Juice

| Decision | Source |
| --- | --- |
| "Réduire les animations" (settings, off by default, in `user://settings.cfg`) stops every move below, the Home idle battle, the combat shake and the hit flash. | #242, #291 |
| Buttons squash and bounce, panels over a dim background pop in, badges wiggle on appearing, owned portraits breathe and hop on a tap, "Jouer" and the next level or floor pulse, Home currencies tick up with flying icons, a capture card sparkles gold (no flash). The Home battle keeps its own idle moves. | #242 |

## Storyteller's Book

| Decision | Source |
| --- | --- |
| 15 chapters (no calendar, removed by #263); a mode chapter not open shows only its condition; found links are listed in "Lignées". The "?" sits top right of Team (placement), Grimoire (captures), Well, Echo, Titan, campaign map and quests; from a "?", back closes the book, from the list it returns to the list. | #224 |

## Declutter

| Decision | Source |
| --- | --- |
| Explanations wait behind a tap: Team synergies and glossary under "Synergies"; Grimoire region completion under "Régions"; sheet stats are cells that open their definition, the lineage shows its button only, the Thread of Fate its count (and "Seulement chez les Gardiens"); quests show name, count and reward chips. Short row captions "Avant" / "Arrière"; no bench hint. | #265 |

## Skill cards

| Decision | Source |
| --- | --- |
| Chips: effect numbers (damage, heal, shield as % of ATK; stun and taunt seconds; energy drained), target, and the energy of an ultimate; no cooldown exists. The Book gets a "Compétences" chapter (passive, ultimate, attack). | #306 |

## Monster sheet tabs

| Decision | Source |
| --- | --- |
| Sheet header: monster on a floating islet of its element, rarity border only; chips in two columns; light and mist (no monster yet) fall back to the rock islet, an unmet monster stands on a grey rock. | #578 |
| Tap on an owned monster: jump and the capture squeak (until element cries exist), at most every 0.7 s; with "reduce motion" no move, the sound stays. | #578 |
| Tabs are Stats, Compétences, Histoire: the progression screen sits under the stats and scrolls with them (level, awakening, then relics and talents), replacing the "Améliorer" tab of #312 (human); relics and talents open over the sheet, and a refresh keeps the scroll (#340). "Niveau +1" repeats every 0.25 s while held; its stat gain shows under the cost. Arrows stop at the ends of the list (Grimoire cards shown, or the team cards). The "i" recap gives matchups, role and lineage and links to the Book; the glossary rows are gone (replaces #218 sections and #265 stat rows). Back from the sheet closes it whatever the tab. | #312 |

## Element icons

| Decision | Source |
| --- | --- |
| A flat round badge of the element color, a one-colour symbol and a highlight, no outline, at 16, 24 and 32 px, scaled by whole steps; the frame shapes are gone: the symbol (flame, drop, leaf, mountain, bolt, snowflake, sun, wind lines) tells the element. A silhouette without sprite is a grey disc. | #231 |

## Sprites

| Decision | Source |
| --- | --- |
| E8-4 ships the 8 PixelLab `idle` strips, E8-6 the 29 others (human call: PixelLab): every monster and enemy has one. | Reviewer, #41; #169 |
| Colors map to Endesga 32 by OKLab distance; Mist and Light colors are kept for their elements (white becomes the lightest grey, light greys squeezed under it). | #41 |
| A sprite carries its element icon in the bottom left corner in combat and placement; the sheet shows the element badge; the large portraits of the sheet and monster screen are at 2x. | #41 |

## Combat effects

| Decision | Source |
| --- | --- |
| A hit flashes the monster white, a KO dissolves it in 2 px blocks over 0.6 s (scaled by replay speed); attack and ultimate keep their colour glow. | #40 |
| Monsters whose lineage synergy is active on their side pulse yellow together from the start of the fight; hidden links do not pulse. | #40 |
| The Hollow palette darkens the Mist enemies of the Hollow lineage (corrupted versions, GDD §4); Echo and Titan bosses and collectible monsters keep their colours. | #40; #169 |
| Photosensitivity, whole game: no full-screen or large bright flash, no saturated red flash, at most 3 flashes per second anywhere on screen (WCAG 2.3.1); "reduce motion" turns shake and flashes off. | Human, #291 |

## Combat animations

| Decision | Source |
| --- | --- |
| Only the monster moves, never its bars: 8 px lunge toward the target, 3 px shake when hit, 1.3x swell before an ultimate, whose effects on targets show 0.3 s later (bars update at once); a heal hops and tints green, a shield swells and tints blue. | #182 |

## Floating combat text

| Decision | Source |
| --- | --- |
| A basic attack pops "Attaque" (small, dim), an ultimate its skill name (big, yellow). Numbers: "-12" damage (red and bigger for ultimates and super-effective hits), "+12" green heal, "[12]" blue shield; nothing for 0. | #183 |
| Popups live in a layer over the replay, rise and fade in 1 s at x1, and spread around a unit; unit views are 96 px wide and cut a long status text. | #183 |

## Fonts

| Decision | Source |
| --- | --- |
| Pixelify Sans stays for body text: gray antialiasing and light hinting render it evenly, so the Silver fallback is not used. | #201 |
| Smallest text is 13 px (fight popups included); titles are Alagard at 32 px, long ones on two lines. | #201 |

## Test build updates

| Decision | Source |
| --- | --- |
| CI signs with the `ANDROID_DEBUG_KEYSTORE_BASE64` secret (alias `androiddebugkey`, password `android`); without it the key is throwaway and nothing is published. | #190 |
| `version/code` is the APK workflow's run number; CI tags its builds `test_build` and writes `build_info.json`, which the game needs to check at all. | #190 |
| The popup shows only over Home; "Plus tard" holds until a newer build or the next launch; only `https` addresses are opened. | #190 |
| Test builds, PR ones included, reach the Supabase project through the `SUPABASE_URL` and `SUPABASE_ANON_KEY` secrets; CI fails on a secret key or a URL that is not `https`, and builds offline without them. | #202 |

## In-app update

| Decision | Source |
| --- | --- |
| The install plugin is built by CI (`plugins/android_installer/`) and added by `addons/mythlings_installer/` (our own addon) to exports with the `test_build` feature only; only those use the Gradle build. | #285 |
| The APK goes to the cache `updates/` folder; "Annuler" or Android back stops the download and does not ask again this session; 30 s without data is a failure. | #285 |
| Without the plugin or when it fails, the release address opens in the browser as before. | #285 |

## Leaderboard screen

| Decision | Source |
| --- | --- |
| "Classements" on the Boss tab opens the Echo, on the Well tab the Well; the four modes switch on the screen, current period only. | #51 |
| A player without a name shows as "Joueur anonyme"; the own row is highlighted and the own rank stays under the list. | #51 |
| A cached list shows its age, with "Hors ligne" when the server did not answer; the cache keeps the 24 last reads, the own rank per account. | #51 |

## Titan rank rewards

| Decision | Source |
| --- | --- |
| Finished weeks are claimed when the day starts and when the Boss tab opens, from a rank read after the week closed (reset + 10 min); the last week played and last week are asked. Offline, nothing blocks the next attempt. | #204 |
| The reward is one line on the Boss tab; the Titan button waits while claiming. | #204 |
| Exhausted monsters are named on the Titan card and greyed on the placement bench, which then cannot be confirmed: the team is changed in the Team tab. | #204 |

## Score server

| Decision | Source |
| --- | --- |
| V1 plausibility: team power within per-level bounds, damage at most 60 times the power, Well floor and attempts within the game's maximum; wide limits in the `config` table. | #50 |
| Rate limit: 30 submissions per 10 minutes and player; refused ones count, a repeat of an accepted id does not. | #50 |
| The top 100 teams show once the reset and the 10 minute grace delay are past, so that no late score can copy them. | #50 |
| A better score is a higher score, then lower power, then fewer attempts; otherwise the first one stays. | #50 |

## Server time

| Decision | Source |
| --- | --- |
| The game time is the phone clock shifted by the difference measured at the last answer; launch and resume ask again before dailies and expeditions, which wait for the answer while the screen stays usable. | #52 |
| Offline since ever: phone time and the launch level cap; offline later: the last difference, cap and reference rank. | #52 |
| `config` holds `level_cap` (30) and `reference_rank` (0 = unknown) until the weekly job (E6-5) updates them. | #52 |

## Weekly job

| Decision | Source |
| --- | --- |
| The Titan and affix rotation need no server job: the game derives them from the week of the server time. | #53 |
| The game sends the Storyteller Rank to `players` at launch and resume; the reference rank is the rounded median of the players seen in the last 14 days (`config`), kept while there is none. | #53 |
| The cap is start + step x Monday resets since the `config` `launch_date` (set by hand at launch), at most 60; without that date it does not move. | #53 |
| Monday 03:15 UTC runs the maintenance, Thursday only reads the server (keeps the Free project active); Echo scores older than 30 days are deleted. | #53 |

## Player name

| Decision | Source |
| --- | --- |
| The default `Conteur-<4 digits>` is drawn on the phone and sent like a chosen name; the server draws one for rows created without a name. | #211 |
| Allowed letters: Latin ones with French and western accents; blocked words are searched without case, accents, spaces, `-` or `_`; the short list avoids words found inside normal ones. | #211 |
| The name screen is offered on the first return to Home or the map after the first campaign win, never at launch; a name the server refuses goes back to the previous one. | #211 |
| Profile: avatars 0 to 3 are Ember Fox, Granite Ram, Reef Hippocamp and Moss Toad (0 by default), whether owned or not; from E10-35 every other monster follows in `monsters.csv` order (index = position after the four, the file only grows at its end), chosen only once owned, a locked one shows as a silhouette and a tap says "Capturez <name>"; `players.avatar` now accepts 0 to 255 (migration 20261203000000, additive, no contract change). The team snapshot is taken when the profile opens and is 24 h old (`balance.csv`), and keeps monster ids and power; an empty team keeps the last one. The name moved from the settings to the profile. | #274 |

## Dev tooling

| Decision | Source |
| --- | --- |
| The debug APK is built on every pull request and on every push to `main` (artifact `mythlings-debug-main`). | Human, session of 2026-11-29 |

## Game flow

| Decision | Source |
| --- | --- |
| Android back / Esc goes one screen up: result → placement (closing an open orders panel first on placement) → home → quit. During a running replay it pauses, or resumes from the pause menu; leaving a fight ("Quitter") abandons its replay. | #19, #337 |
| The placed team and its orders are kept between fights while the app runs; nothing is saved yet. | #19 |
| "Modifier l'équipe" (now the "Équipe" icon) goes back to placement with the team and orders kept; "Revoir" rewatches the same fight. | Human, #119, #272, #295 |
| M1 fight: level 1 ember_fox, tide_sprite, granite_ram, lantern_wisp, storm_hare against a fixed level 1 team and seed (about 38 % of sampled placements win). Stand-in until encounters are data (E5-1). | #19 |
| The temporary dev menu of #116 is removed; the demo scenes stay for desktop use. | #19 |

## Home and navigation

| Decision | Source |
| --- | --- |
| Home has no mode cards: top bar (name, rank, XP, gold, scales, Mist Shards), quests and settings side buttons (the book waits for #224), the idle scene, the chest and "Jouer"; modes are in the navigation bar (replaces the six cards of #36). | Human, #216 |
| Réglages sits on the right edge under the top bar, Quêtes (later the book) on the left; the profile button of #274 goes above Réglages. | #273 |
| A locked tab or quests button tells its condition with the progress ("Rang de Conteur 3 : 2/3"). | #216 |
| Tabs without a screen yet show a "Bientôt" placeholder; Android back returns from them to Home. | #36 |
| The sound, music and vibration switches sit behind a "Réglages" button on Home. | #36 |
| Unlock thresholds are in `mode_unlocks.csv` (`UnlockRules`); an unlisted mode stays locked. Completed chapters are not stored on their own: `Campaign.chapters_done` derives them from the level stars of C3 v2. | #122; #27 |

## Home side menu

| Decision | Source |
| --- | --- |
| Round gold-trimmed icon buttons on the left edge: Quêtes, Réglages (Calendrier removed, #263); Livre comes with #224. Locked entries show a padlock and "rank/needed", a tap tells the condition for 2.5 s (replaces the disabled button of #216). | Human, #259 |

## Navigation bar

| Decision | Source |
| --- | --- |
| Six icon tabs: Équipe, Grimoire, Aventure (Home, raised), Puits, Écho, Titan (Expéditions removed, human, #271: the chest of Home only); only the current one is named, under it. The Boss tab is split into Écho and Titan (replaces the single tab of #36 and #55). | Human, #219 |
| A locked tab shows a padlock and tells its condition above the bar for 2.5 s. | #219 |
| "!" badges: a quest to claim (on Aventure), monsters new since the last Grimoire visit (or launch, not saved), Echo and Titan attempts left. | #219 |
| Screens opened from the bar fade in over 0.15 s; Quests gets the same "Retour" button as the other sub-screens. | #219 |

## Tutorial engine

| Decision | Source |
| --- | --- |
| A tutorial is a chain of `tutorials.csv` rows named after its first step; a trigger is "<screen>" or "<screen>:<fact>". | #325 |
| A step with a target advances by playing and offers "Passer"; one without offers "Suivant" and "Passer"; a single line only "Compris". | #325 |
| A last step pointing at a tab ("nav_<screen>") ends when that screen shows. | #325 |
| Lines already read show again until a step without target (the fight) is reached; a chain never jumps over such a step. | #325 |
| The Book lists "Revoir les tutoriels"; replaying one resets it and opens its tab when the player has it. | #325 |

## Grimoire

| Decision | Source |
| --- | --- |
| Monsters are listed by element, then rarity. A monster is owned, seen (not owned, Thread of Fate above 0) or unknown; an unknown one shows "???" instead of its name (replaces "names always show" of #37). | #37, #218 |
| Completion = owned share, per region (its campaign captures) and per element; a hidden link shows on a sheet once both monsters are owned; skills show their text and the ultimate its energy cost (no cooldown exists; replaces the hold to read of #37). | #218 |
| A monster not owned shows its silhouette, element, rarity, lineage, role and Thread of Fate; stats, skills and Grimoire text stay hidden. | #37 |
| Stats on a sheet are the monster's current ones (level, awakening, relics, stat talents), computed by the core in fight order. | #37 |
| A skill's description shows when its button is held; a monster without a Grimoire text yet shows a blank page line. | #37 |
| Numbers are exact below 10 000, then rounded to one decimal with k, M, B. | #37 |
| The sheet shows the description as a subtitle under the name and the Grimoire entry in the body, both only once owned. | #156 |

## Capture clarity

| Decision | Source |
| --- | --- |
| "Rencontré" keeps its #E10-5 meaning: not owned, with a Thread of Fate above 0 (a win could have captured it). | #326 |
| A met cell shows the earliest capture place only (campaign first, else the Well); the sheet lists them all. | #326 |
| The level panel shows the chance and Thread of Fate of every capturable monster, owned ones too (a duplicate gives fragments). | #326 |
| On the result, escaped monsters are reward tiles "Raté" / "Fil n/max", so a capture still fits without scrolling; a duplicate card is headed "+n fragments" and says "Déjà capturé". | #326 |

## Team screen

| Decision | Source |
| --- | --- |
| A tap adds a monster to the team or sends it to the bench, saved at once; there is no confirm button. | #70 |
| A newcomer takes the first free cell (front row first, left to right); monsters that stay keep their cell and orders. A sixth pick is refused with a message. | #70 |
| Monsters are listed by level (highest first), then id, so rows do not move on a tap. | #70 |
| Each monster has a short `monster.<id>.description` and a Grimoire entry `monster.<id>.grimoire` in `strings.csv` (not a separate CSV: it is the only file for French text). | #42 |

## Team screen redesign

| Decision | Source |
| --- | --- |
| Two taps on the Team grid move a monster or swap two; orders stay with the monster. A tap on a card still adds or removes it (replaces nothing of #70). | #217 |
| Cards sort by level (default), power, element or role, and filter by one element or role; the choice is not saved. | #217 |
| A tap on a card opens its panel (replaces the add or remove on tap of #70 and #217). A card drags after a 0.25 s hold (a quicker swipe scrolls); a newcomer dropped on a taken cell replaces its monster; a monster dragged to the cards is benched. "!" = a level, a star or a new talent can be paid (relics left out). Synergies: elements, what they beat, lineages with an active bonus, active links. | #255 |
| The dragged monster (2x sprite, 80 % opaque, shadow) sits wholly above the finger, its bottom 16 px over the touch point; the drop goes to the cell under the finger, framed in gold meanwhile. | #339 |

## Monster screen

| Decision | Source |
| --- | --- |
| The progression screen opens from "Faire évoluer" on the Grimoire sheet of an owned monster. | #38 |
| Level up and awakening are confirmed by a long press; a short tap only says so. An action the core would refuse is disabled; each shows owned / cost. | #38 |
| Without a level cap from the server (E6-4), the cap is that of week 0. | #38, #52 |

## Relics and talents screens

| Decision | Source |
| --- | --- |
| Relics and talents are two panels over the monster screen, opened by "Reliques" and "Talents". | #72 |
| Relics: pick a slot and a stat, then hold "Forger" (empty slot) or "Reforger" (other stat) or "Améliorer"; the current and next bonus are shown. | #72 |
| Talents: one tier at a time (opens on the first free one), the three options with value and text; holding one chooses it, holding the chosen one costs nothing. Locked tiers stay readable. | #72 |

## Screen template

| Decision | Source |
| --- | --- |
| Menus share 8 px margins; the card grids of the team and Grimoire lose 2 px per card to fit them. | #319 |
| The "Back" and "Close" bottom buttons became the "‹" of the header (the sheet keeps "×"); the amber bottom button is for actions only, so some screens have none. | #319 |
| The "claim all" quests button, when shown, and the Echo and Titan fight are the bottom button. | #319 |
| Popups (expedition gains, update, name, quick panels) and the campaign map, placement and fight screens keep their own layout. | #319 |
| Replaces part of #317: the Echo and Titan screens now have a header back button to the hub. | #319 |

## Titles

| Decision | Source |
| --- | --- |
| Titles come from goals the core checks (days played, levels cleared, monsters captured, rank, Well floor, a max awakening, a unique relic, Titan top 100); nine to start, names and goals in `titles.csv` / `strings.csv`. Arena titles come with #558. | #559 |
| Unlock checks run each time Home is refreshed (back from a fight, a purchase), with a "Nouveau titre" message; one title worn at most, under the name on the profile, the popup and leaderboard rows. | #559 |
| The leaderboard view gets `title_id` (from `public_profile`) in a new migration; a client without it shows no title. Needs `db push`. | #559 |

## Online account

| Decision | Source |
| --- | --- |
| The anonymous sign-in runs silently on opening and resume when `config/env.cfg` exists; no screen, no error shown. | #49 |
| The session (tokens) is a plain JSON file in the app's private storage, apart from the save. A refresh the server refuses starts a new anonymous account. | #49 |
| `HTTPRequest` is a node, so it lives in `scenes/net/`; `core/net/` takes it as a transport. | #49 |

## Leaderboards

| Decision | Source |
| --- | --- |
| Daily Echo keeps the best of its 3 attempts. | Human, #6 |
| Tie-break "fewest attempts" = attempts used up to and including the best score. | Human, #6 |

## Campaign map

| Decision | Source |
| --- | --- |
| The levels climb a winding path from the bottom (84 px apart) over the fight ground of the region; the trail is gold as far as it is won. | #323 |
| Only the first open level not yet won is amber; Guardians are bigger, in a gold frame. | #323 |
| A locked node takes the tap and names the level to win, with its region when it is another one, for 2.5 s. | #323 |
| The map opens centred on the level to play; another region opens at its start, or at its end once won. | #323 |

## Screens

| Decision | Source |
| --- | --- |
| The whole game sits inside the safe area, at most 420 wide and centred; the margins show the plain background color. A tall phone (height at least 1.9 widths) keeps 12 px more at the bottom for its rounded corners. | #310 |
| Under 660 px of height the placement is compact: 64 px cells, 48 px bench, narrow margins, no bench gap. | #310 |
| Ligatures are off on the pixel font (its import settings): its ligature glyphs render wrong. | #136 |
| The result screen appears 1 s after the last event, so the final KO stays visible; outcome texts reuse the `ui.combat.result.*` keys. | #17 |
| "Skip to result" shows on a replay only after that fight was won on the same screen; a new input resets it. Keeping it across sessions belongs to the save (M2). | #17 |

## Événements and Marché

| Decision | Source |
| --- | --- |
| Tabs: Équipe, Grimoire, Aventure, Événements, Marché, all always open (replaces the Puits and Boss tabs and every tab padlock of #219 / #317); the bar has no locked state left. | Human, #395 |
| Back from the Well, the Echo or the Titan returns to Événements, and the Well has a header back button (the hub of #395 is replaced by the event cards of #396). | #395 |
| The Événements badge shows while the Echo or the Titan has an attempt left; the Well counts no tries, so it never adds one. Marché has none until a shop has stock. | #395 |
| Event cards (`events.csv`, one row = one card, in order): the Well shows the next Guardian and floor and has no countdown (it never renews); Echo and Titan count down to their daily and weekly reset (redrawn every 20 s). A locked card keeps its silhouette and says "Bientôt" with the condition; rows without a screen (Balanced Titan, seasonal Well, limited events) are short "Bientôt" cards with the condition or a teaser. | #396 |
| Marché cards (`shops.csv`, one row = one card): catch-up shop (Écailles), unique relics (Éclats de Brume) and a seasonal teaser; the header shows the two shop currencies. A shop opens its `screen` once #391 / #392 fill it, until then the card is disabled and says "Bientôt". | #397 |
| Événements and Marché each have a "?" opening a Book chapter of the same name (`events`, `market`); the tutorials still start on the Well, Echo and Titan screens, reached through Événements; Android back from those screens returns to Événements (#395). | #398 |

## Boss hub

| Decision | Source |
| --- | --- |
| The Boss tab uses the Titan icon; it is locked only while both bosses are, and then tells both conditions. | #317 |
| A locked boss card is disabled and shows its condition; the Boss badge shows if either boss has an attempt left. | #317 |
| Tapping the Boss tab on an Echo or Titan screen returns to the hub (no on-screen back button); the hub has no "?" help (replaced: Événements and Marché have one, #398). | #317 |

## Home path

| Decision | Source |
| --- | --- |
| The Home path winds gently across the lower middle (170 px above the bottom, 80 px wide); the team and wild monsters follow its curve, each on a soft shadow. | #318 |
| The parallax drift and the moon are gone: the ambient motion is fireflies, mist, lantern flicker and swaying plants. Monsters stay at 1x, their pixels kept square. | #318 |

## Vocabulary

| Decision | Source |
| --- | --- |
| One French word per thing, listed in `docs/VOCABULARY.md`: "monstre" (not "Mythling"), "vous" outside dialogues and lore, "Récupérer" for any reward, "essai", "ligne". | #331 |

## App icon

| Decision | Source |
| --- | --- |
| A Mythling asleep on a mossy grimoire under a crescent moon (concept B). | Reviewer (human pick), #350 |
| The adaptive foreground is shrunk to stay whole in the 66 dp safe circle; the themed icon is a white silhouette with the dark lines as holes; the legacy icon is a squircle, the store icon a full square and also the project icon. | #350 |

## Balance audit

| Decision | Source |
| --- | --- |
| The audit player keeps the starter team and cells, plays campaign, sweeps, Echo, Titan, Well then replays, and collects expeditions 1 / 2 / 3 times a day for 5 / 20 / 45 minutes; one fixed seed; no Titan rank rewards. | #369 |
| Campaign enemy levels (#372): levels 1 to 7 keep their values (a new player always wins the first fights); from 8 on, enemy level = the level giving ~70 % (Guardians ~40 %) to the 45 min profile's team at its first try, smoothed (median of 5, never lower than the level before). Well floors keep their values (reference teams in `tests/fixtures/well/`); follow-up. | #372 |

## Studio identity

| Decision | Source |
| --- | --- |
| "Mistling Studio": a mist wisp asleep in a storyteller's lantern (concept B), original pixel art in palette A. | Reviewer (human pick), #379 |
| Two lockups, wordmark in gold and cream on dark, in browns on light; files are scaled by whole steps from the 48 px grid. | #379 |
| The boot splash is the studio icon (256 px square, 5x the 48 px grid) on the palette background, then `scenes/boot/boot` is the main scene: "Mistling Studio" fades in under the icon (1.5 s), then the title "Mythlings" (1.2 s), a tap skips, then the game loads. Shown on every launch (no setting); the Android 12 launch screen takes the app icon and the same background colour. | #380 |
| Souls: one shared pool (`currencies.souls`) pays monster levels with gold; monsters hold no XP (C3 v7). | Human decision, #411 |
| Migration v6→v7: sum of every monster's stored XP becomes `souls`, 1:1. | #411 |
| Wins give a flat `souls` amount per level (`campaign_levels.csv` `souls` = old `xp` x 5, same total for a full team), credited once to the pool and as Storyteller XP; expeditions keep the per-bench-monster rate (`expedition_souls_per_monster_hour`). `PlayerState.add_souls` and `grant_win_souls` replace the monster-XP methods; `Leveling.souls_to_next` replaces `xp_to_next`; `balance.csv` `level_souls_*` replace `level_xp_*`. | #412 |
| Souls show in the result list as a normal currency tile; the per-monster `xp` reward entry is gone. | #411 |
| Result and gains dictionaries keep their `"xp"` key for expeditions (`gains["xp"]`, per monster id, summed into Souls); campaign results use `"souls"`. `level_panel` reads `souls`; French "XP" became "âmes". Renaming the expedition key is a scene story. | #412 |
| Intro video: seen flag in `user://settings.cfg` `[intro] seen` (no C3 bump); plays on its own only for a player with no campaign star (others get it marked seen); Book "Prologue" button above the chapters replays it; video sound follows the sound switch, music is paused meanwhile. | #427 |
| Patch notes: dates are `YYYY-MM-DD` text; a first read (nothing saved) shows only the latest update the build knows; unknown build date (editor, release without `build_info.json`) = no upper limit; last read lives in `settings.cfg` `[notes]`; CI adds `date` to `build_info.json`; every player-visible PR adds a line. | #362 |
| Region 3 yōkai ids and kits follow the generated sprites: pond_kappa (common Guardian), stone_komainu (common Blade, replaces the Oni), karasu_tengu, jorogumo_weaver (rare Binder), yuki_onna (epic Arcanist), kyubi_kitsune; stats re-budgeted to 1000. | #384 |
| Fight speed: saved in `settings.cfg` `[fight] speed` on each change, read at every replay setup (fights, restarts, sweeps all go through `fight_screen`); no speed is locked by progression yet, the fallback is the highest speed not above the saved one. | #367 |
| Team lineup (E10-33): a tap on a placed monster sends it to the bench, a hold (LongPressButton fill, 0.4 s) picks it up and every other slot pulses (alpha 1 to 0.55, none with reduce motion); a tap on a slot moves or swaps it, a tap on the picked slot or anywhere outside the slots cancels; holding an empty slot does nothing; drag and drop and the bench card (details) unchanged; the old "select by tap" is gone. |
| Upgrade marks (E10-34): Grimoire cards and the Grimoire tab dot use `TeamInsight.is_upgradable`, the rule of the team screen, with the server level cap; the tab dot also stays for a monster not yet seen; cards refresh when the sheet closes and when the tab opens, the tab dot on every bar refresh. |
| Element chart (E10-36): primal triangle left, celestial right, cycles read from `TypeChart.BEATS` starting at Flame and Rock (clockwise); a lit element shows its arrow out in gold and the arrow in in red; the legend gives the two multipliers from `balance.csv`; Light and Mist stay in the Book's text page, not in the chart; the recap of the monster sheet now scrolls so the chart fits 640 px.  |
| Result screen secondary row (E10-38): Ghost buttons 48 px high (main stays 56), 16 px icon left of a 12 px label, so Revoir, Équipe, Retour and Accueil read as quiet actions under the main button. |
| No hover on touch (E10-37): at startup, when `DisplayServer.is_touchscreen_available()`, `TouchTheme.flatten_hover` makes `hover` look like `normal` and `hover_pressed` like `pressed` (styles and font colors) in the shared main theme; desktop mouse hover and the pressed/selected looks are untouched; PopupMenu rows (no `normal` style) keep their highlight. |
| Nouveautés letter (E10-43): a round letter button with a red badge in the right side menu of Home (between Profil and Réglages); it opens the unread updates (newest first, grouped by kind in the order Nouveau, Amélioré, Corrigé), else the whole history; opening it marks the newest update read (`PatchNotesRead`) and clears the badge; it opens by itself once, on the first visit of Home after an update (a read date older than a note of this build), after the expedition gains and name popups and never during the tutorial or intro; a new player (nothing read yet) only gets the badge; only a game that owns real device settings (not a test state) has it. |
| Réglages hold game settings only (E11-13): the Book entry is gone from them, the Book stays on the Home side menu and the "?" buttons; tutorial replays are in the Book ("Revoir les tutoriels"). |
| Swipe between tabs (E10-39): a press-to-release move of at least 25 % of the width, or 40 px at 700 px/s, and at most 0.6 vertical per horizontal, goes to the next or previous tab of the bar (no wrap); not from the bar, over a popup, the Book, profile, fight, monster sheet, team panel or settings, on a SideScroll or slider, or once a drag-and-drop started; the new screen slides 48 px in with the usual fade, and switches instantly with reduce motion. Locked tabs no longer exist (E10-48), so none is skipped. |
| Auto mode (E10-50): an "Auto" toggle above "Combattre" on a won level; the confirmed team starts a run (`AutoFarm`), then after each win the result shows "Combat n" with the summed gold and Souls and a 3 s countdown ("Prochain combat… n", "Arrêter") that replays the same level with the same team through the usual path, no placement; it stops on a defeat, a new monster (shown on that result), Arrêter, back, pause > Quitter, Home or any other screen, or the app losing focus; fights are normal ones, so gains, quests and Thread of Fate are unchanged and the fight speed setting applies; the counter shows gold and Souls only. |
| Drag-scroll on cards (E10-58): `MotionDirector`, which already watches every node, sets `mouse_filter` PASS on each button found under a ScrollContainer, so the drag reaches the list and the button cancels its press on scroll begin; a tap still presses it; long-press buttons and the team drag-and-drop were already PASS and are unchanged; buttons outside lists keep STOP. Only a real phone shows the scrolling itself (ScrollContainer scrolls on touch only), so the test checks the list is handed the drag. |
| Element style (E10-40): `ElementBackdrop` draws the palette color of the element at 20 % alpha under a 38 % motif (flame drops, waves, leaves, rock chunks, bolts, frost crosses, sun rays, mist puffs) in the corners and bottom, away from the sprite; behind Grimoire cells and the sheet's portrait frame; a monster never met (and any unknown element) stays neutral; the rarity frame is untouched; static, so reduce motion changes nothing. |
| Dropdown labels (E10-59): the two Grimoire filters read "Éléments" and "États" while nothing is chosen ("Tous les éléments" needed 174 px for 168); a test measures every choice of the Grimoire and team dropdowns on an unclipped copy and wants it to fit the button at 360 px. |
| Region 3 scenery (E15-2): `forest_lanterns` is a fight and map place of its own (olive moss ground, warm firefly motes) with four props: torii, stone lanterns, bamboo and hanging paper lanterns, all in the muted palette; the same drawing serves the campaign map ground. Home already is a twilight forest, so it gets no region variant. The six yōkai sprites (48x48, `monster_<id>_idle.png`, C2 naming) come from the human's files, converted to the game palette. |
| White sprites (E15-2): `yuki_onna` and `kyubi_kitsune` may keep white (`ffffff`) on top of their element palette (`PaletteQuantizer.WHITE_ALLOWED`, used by `run_quantize.gd` and the palette test), human decision; every other monster keeps white reserved to Light. |
| Team auto-fill (E10-49): `TeamBuilder.auto_fill` takes the five most powerful monsters, swaps the weakest not reserved for the best guardian and the best support when none of them is in (only when owned), puts guardians, blades and stalkers in the front row and the rest behind, strongest first from the left, a full row spilling into the other; ties break on the id; the old team's orders are lost; the Auto button of the team screen asks twice ("Remplacer l'équipe ?", 3 s) before replacing a non-empty team and acts at once on an empty one; not offered in fight placement. |
| First letter (E10-44): the welcome (`notes.welcome`) is the oldest message, dated 2026-11-30 (E10-66), and the 2026-12-03 message holds the big changes and the player-visible PRs merged since the notes began; a new player reads only the latest update, and the welcome stays in the mailbox as the oldest message. |
| Capture reveal (E10-57): only a new monster (not a duplicate or a missed roll) gets it, before the gains, one after the other in the order of the result; black shape wobbling and growing 1.4 s on a gold glow, a brief light-up of the monster alone through `FlashBudget` (never full-screen, #291), sparkles, then the close-up (sprite x4) with "Capturé !", name and rarity, and "Suivant" fading in last; a tap skips to that end (never past "Suivant"); reduced motion is a 0.3 s fade without light-up; the squeak is an original two-chirp sound made by `tools/audio/build_capture_sound.gd` (CC0), its pitch 0.85 to 1.35 fixed by the monster id, played through the sound setting; the auto mode already stops on a new capture; shown once per fight ("Revoir" skips it); a skip kills the wobble. |
| Sprite centring (E10-54): `MonsterSprites.frames_for` (fight, Home path, boss stage: monsters standing on a ground) places every frame by the visible pixels of the idle strip, centred horizontally with the feet on the bottom row, the same shift for all animations; `MonsterSprites.portrait_texture` (Grimoire, team, avatars, sheet, reveal) centres the idle frame on its visible pixels both ways. Frames are rebuilt in memory, no sprite file changes. |
| Currency icons (E10-51): `CostLabel` (RichTextLabel) turns `{gold}`, `{souls}`, `{scales}`, `{fragments}`, `{essences}`, `{mist_shards}`, `{awakening_shards}` and `{element:<id>}` of a string into 16 px inline icons; a cost the player cannot pay is red (`CostLabel.danger`); `CostLabel.replace(label)` swaps a scene Label in place. Used by the monster sheet and its panels, level panel, Well floors, Titan rewards, dailies summary, expedition gains, shop prices and duplicate-fragment cards. Button costs (forge, reforge, upgrade) keep their number in the text and show the gold icon on the button. Glossary and Book prose keep the words. |
| Level bar (E10-53): the stats tab shows a bar of Souls owned over Souls needed for the next level (`EnergyBar`), turned gold (`ReadyBar`) when the level can be bought (enough Souls and gold) and full at the level cap; the "Niveau +1" button was already the primary one. Costs stay in words until the currency icons story (#409). |
| Story once (E12-9, part): a story scene (level, before/after) plays once and never again (`StorySeen`, `user://settings.cfg`, not PlayerState): a lost try, a replay, a sweep or a second visit to the placement stays quiet; a level not won yet with a scene still to read wears a small scroll (16 px) on the map; a won level never does. Still to do from the story: the `chapter_intro`, `chapter_end` and `titan_intro` triggers (they need new story lines) and re-reading in the Book. |
| Display scale (E10-55): `MonsterDisplay.SCALES` (display only, default 1) enlarges 13 small sprites by 1.25 (visible height under about 30 px, chosen on the idle strip: target 34 px, steps of 0.25, max 1.5 and 44 px wide); applied to the fight sprite (about its feet), `MonsterPortrait` (about its centre: Grimoire, team, sheet, reveal; avatars stay at 1) and the Home path sprites. Pixels scale unevenly at 1.25, accepted for the gain in readability; the factor can go back to 1 per monster. |
| Pacing check in CI (E13-6): `balance.yml` runs `tools/balance/check_pacing.gd` on PRs touching `data/`, `core/` or `tools/balance/`; any profile that is `faster`, `slower` or `not_reached` against "Pacing targets" fails the job, the CSV is the `pacing-report` artifact. All three profiles are on target today. |
| Storyteller XP icon (E10-52): `xp_storyteller_16/24` (a scroll, drawn by `tools/icons/build_icons.gd`, `UiIcons`) shows the Storyteller XP in the reward tile, the quests and the daily summary (`{xp}` in `CostLabel`); Souls already had `currency_souls` and show it through the same tokens. The XP icon is a scroll, not a star, to stay apart from the awakening shard. Home rank bar and profile show no XP number, so they carry no icon. |
| Icon taps (E10-61): `tooltip_text` never shows on a phone, so a tap on a currency, element or Storyteller XP icon opens its glossary entry in `InfoTooltip` (`IconTap`: press and release within 12 px; a drag is left to the scrolling parent, the control passes events up). `CostLabel` wraps each icon in a `[url]` (`meta_clicked`), `CurrencyChip` and the reward tiles use `IconTap.attach`. New term `xp_storyteller` in the glossary. Inside a button, the button keeps its tap. |
| Fewer network calls (E14-3, docs/PERF_DB.md fixes 4): `RankReport` sends the Storyteller rank when it changed and otherwise once per game day (what the server took is kept in `user://net/rank_sent.json`; the call also refreshes `seen_at` for the weekly median); `ServerState.sync` answers from memory for 5 minutes after an answer (a resume), measured on the app uptime and only while the phone clock agrees with it within 30 s, so a changed phone clock still asks at once; a launch and `sync(true)` always ask; a failed sync is retried at once. The cache TTLs, the offline queue and the 429 backoff are unchanged. |
| Name and avatar refusals (E6-30): a `23514` is read by its message: `players_avatar_check` is an avatar refusal (the name is kept, the avatar goes back to the last one the server took, no popup), `players_pseudo_check` or `pseudo not allowed` is a name refusal (back to the last accepted name, popup once per refused name per session), any other is neither (the values stay pending). Migrations are applied by hand with `db push` after the merge (documented in `server/README.md`), not by CI: no secret for it and no unreviewed schema change in production. |
| Level costs (E13-10): `level_souls_base` 125, `level_souls_growth` 1.136 (cheap start, steep end) and `level_gold_base` 18 so Souls drain without slowing the first days; pacing stays on target. | #415 |
| DB optimisations (E14-2): `score_rank` (a count through `scores_ranking_idx`) serves `my_rank` and the rank of a submission answer; the `leaderboard` view asks "is the period closed" once per period; `weekly_maintenance` deletes answered submissions older than `submission_keep_days` (14, `config`). Same results (`server/tests_perf.sql`), 5 to 35 times faster. Human decision (on #377): no `leaderboard_top` RPC, 17.6 ms behind the 5 min client cache is enough and contract C4 stays frozen (look again past 50 000 players); no purge of Titan scores, a late claim works whatever its age (look again when `scores` passes 300 MB of the 500 MB Free limit). |
| Nouveautés as messages (E10-66): the letter opens on one row per update, newest first, titled "Nouveautés du 3 décembre" (months from `strings.csv`), with the number of changes and an unread dot; a tap opens that update's devlog (new, improved, fixed) and reads it, "Retour" and Android back return to the list. Read state is per date (`PatchNotesRead.read_dates`, besides everything up to `last_read`, so a file from before keeps what it had); a player who read nothing has only the latest message unread, and the history behind it counts as read once they open one. The letter opens by itself at most once per update (`offered`). |
| "!" chain (E10-62): `TeamInsight.available_actions` names what can be paid (`level`, `awaken`, `talent`; `is_upgradable` is built on it); the "!" goes nav → Grimoire/Team card → Stats tab of the sheet → the button itself (Niveau +1, Éveil, Talents), each shown only if the one below is, and cleared when the action is paid. `Badge.attach_alert` is the one way to put it (same look and place). Quests: the "!" of the Home entry ends on each claimable quest button and on "Tout collecter". Second part: the Talents panel marks the tab of the free tier and the talents that can be paid; the Echo / Titan fight buttons and the expedition "Récupérer" carry the "!" of their entry (the AFK chest and the event cards already had theirs); a new monster keeps its "!" on its card, and the tab's, until its sheet was opened once (kept for the session). The Nouveautés letter points to the unread message (E10-66). |
| Chapter 3 story (E15-3): two more scenes after levels 5 (Jorōgumo, threads cut by the Mist) and 15 (Yuki-onna hears a voice singing "Léthé"), same shape as chapters 1 and 2 (3 lines, after-level); Léthé is only hinted, never explained. | #386 |
| Pre-fight composition (E10-64, part 1): no bench and no "Annuler": "Retour" (bottom left), "Auto" and "Combattre" make the bottom bar; an empty cell shows "+" and opens a sheet of the owned monsters not on the grid (tired ones left out); a tap on a monster opens its panel (name, orders, "Retirer"), a tap on an empty cell then moves it; drag and drop moves or swaps and every cell glows while dragging. Auto (`PlacementAuto`): Guardians and Blades in front, Arcanists and Stalkers behind, the other roles where there is room (behind first), empty cells filled with the strongest free monsters (power, then the lineage already most present, then id), orders never touched. Still to do: the region stage as a backdrop, bigger monsters with level and power chips, the ghost preview on the hovered cell. |
| Forced first path (E12-10, part 1): `tutorials.csv` has a `forced` column; the steps Jouer, level 1, placement and the Team tab are forced: a pointing hand, the touches outside the control are taken by four blockers around it, no skip button. It never locks the game: the blockers exist only while the control is on screen, and a forced step whose control stays missing for 3 s is passed for the session and logged. "Passer le tutoriel" in Réglages (shown while a tutorial runs) ends them all, for veterans. Progress is saved per step, so a restart resumes at the same step. Still to do: the Storyteller welcome dialogue, the drag of the new capture (needs #476), the level-up and chest/quests steps, the closing line and reward, and the first-open steps of the later modes. |
| Guided first session, part 2 (E12-10): the Storyteller welcomes a new player once with two lines in the story box (`dialogue.welcome_*`, kept by `StorySeen`), before the first hand; `forced` 2 steps end when their control is touched (a release inside it), so the hand never sticks on a control that stays on screen; three tutorials start from facts (`can_level`, `chest_ready`, `claimable_quest`, held by `main`) and come before the Grimoire hint: the first level-up (Grimoire tab "!" → the card → Niveau +1, the Souls told in one line), the chest, and the first quest to claim. Still to do: the drag of the new capture into the team (the #476 screen is in), the closing line and its reward (the amount is a balance choice), and the first-open steps of the later modes. |
| Guided first session, review of part 2 (E12-10): the guide asks its facts only while a tutorial waiting for them is not over, and `_first_to_level` is kept until the state changes (0 ms per frame once done, was 18 ms with 30 monsters); the Niveau +1 step is `forced` 3: it ends when a level was gained (`done_source`), never on a short tap of the hold button; "Passer le tutoriel" shows while a tutorial that starts forced is left; players who already levelled a monster, collected the chest or claimed a quest are not walked through it (`_skip_what_was_done` at launch); `ui.tutorial.home` no longer repeats the welcome; a line may carry `{alert}`, the round red "!" (`alert_16/24` icon of the kit, at text height, in the red of palette A, a little brighter than the badge of the tab). |
| Guided first session, part 3 (E12-10): once `first_session` and `first_levelup` are done, a player who was welcomed hears the Storyteller send them off ("À vous de jouer, Conteur !", once, `StorySeen`) and gets the `balance.csv` `tutorial_reward_souls` (500 Souls, decided by the human on #485), told in a second line with the Souls icon (`dialogue.closing_2`; a line may carry an `arg` and currency tokens); "Passer le tutoriel" marks the closing as seen, so a veteran who skips gets neither speech nor reward. Dropped: the drag of a new capture into the team (the team is full at the start); the first-open steps of the later modes are #327 to #330. |
| Composition, part 2 (E10-64): the placement screen stands on the `FightBackdrop` of the fight to come (region, Well, Echo with its element, Titan; still, no motion); monsters are drawn at 64 px with a level chip under them; chips at the top give the team's power and the lineage bonuses and hidden links it wakes (`TeamInsight.synergies`); while a monster is dragged, the hovered cell shows it as a ghost (one cell at a time). Cells stay 96 px wide (3 fit the 360 px screen). |
| Marché redo (E10-63): the Marché hub shows the open shop as a big card with its sign (a currency icon) and one line, and the closed ones as small locked tiles ("Bientôt", no teaser) under it; the catch-up shop is "Comptoir des Écailles", a 2-column grid of tiles (goods icon, quantity, name, stock "4/5", price with the Scales icon; grey and red price when too poor, "Épuisé" stamp when sold out). A tap asks for the target in a sheet of portraits / element icons, then a confirmation ("Vous donnez … et vous recevez …"), then a reward pop; the long press and the dropdowns are gone (the confirmation is the guard). "?" explains the shop in two lines; a currency tap already names it. Android back closes a popup first. |
| Profil and Réglages redo, part 1 (E10-65): the Réglages sheet is full height with three sections (Son: switches with a volume slider for sounds and music, 0 to 100 %, saved in `settings.cfg` `sound_volume` / `music_volume`, default 100; Affichage: reduce motion; Compte: skip tutorial, Nouveautés, Revoir le prologue, Crédits), neutral rows (the switch carries the colour) and the version with the build day at the bottom. Credits are a text popup (fonts OFL, Kenney CC0, Juhani Junkala CC0, ElevenLabs, Mistling Studio). Not in this part: the Profil card (avatar picker, stat tiles), the gear in its header, the fight speed default, the short player id with copy. |
| Réglages, part 3 (E10-65): Affichage gets "Vitesse des combats au départ", one button per replay speed (x1 x2 x4), written to the same `settings.cfg [fight] speed` as the in-fight button (the last change wins either way). Compte starts with "Identifiant : XXXXXXXX" (first 8 characters of the Supabase user id, upper case) and a "Copier" button copying the whole id ("Copié !" until the sheet opens again); the row is hidden without an account. |
| Profil redo, part 2 (E10-65): full-height sheet, back on the left and a gear on the right (closes the profile and opens Réglages; back from Réglages lands on Home). Card: 96 px avatar with a pencil (both toggle the avatar picker grid under it, closed on each opening), the name as a flat button with a pencil (rename popup), rank and "XP x / y" with the XP icon. Five tiles, two per row: Monstres, Meilleur étage du Puits, Étoiles de campagne, Titan (Free best of the week), Jours de jeu (`calendar.days`). The player name in the Home top bar also opens the profile. Fight speed default and short id + copy are left for part 3. |
| Home Jouer button (#496): fixed 200 px wide, centred, subtitle clipped with an ellipsis instead of growing under the AFK chest; the subtitle reads "Niv. N · Région" so the level number is never the cut part. |
| Story triggers, part 2 (E12-9): `dialogues.csv` moments `before` (first try, before placement) and `after` (first win, before rewards) keep their names (StorySeen keys unchanged), plus `chapter_intro` (only on a region's first level), `titan_intro` (only on its guardian level) and `chapter_end` (only on its last level), checked by `Dialogues`. A first try plays chapter_intro, titan_intro, before as one scene; a first win plays after, chapter_end; each moment is marked read on its own, and the map scroll counts all five. One Storyteller line per new moment and region (9 lines). Audit: levels 01 before = before_level (now after the chapter intro); 05/15 after and 10 before/after = before_level/after_win; 20 before = before_level after the titan intro; 20 after = after_win before the chapter end; welcome and closing stay tutorial scenes. Re-reading in the Book is part 3. |
| Region 4 `granite_forges` (Forges de Granit): 20 levels, Guardians 10 and 20, opens after region 3, ids `forges_NN`. Six Norse monsters, six per element (36), ids and elements from the human sprite set: `stone_troll` (rock common Guardian), `huginn_raven` (frost common Stalker), `surtr_ember` (flame rare Support), `sleipnir_steed` (storm rare Binder), `ratatoskr` (sylve epic Stalker), `jormungandr_coil` (tide legendary Guardian, level 20 only); hidden link `world_tree_news` (Ratatosk + Huginn). Kits copy the same-role monsters of region 3. No Titan data (rotation is per element). | #387 |
| Region 4 enemy levels ramp 52 to 58; first-win rewards 118 to 137 gold and 298 to 364 Souls. Souls are cut to 35 % of the previous ramp (reviewer allowed enemy level / reward tuning on #504): with the sprite ids and elements, full Souls put the 20 min profile at 175 days (target 190-240). | #387 |
| Pacing target of the 20 min profile relaxed to 190-240 days to 95 % power once region 4 is in (it speeds light players up; 45 and 90 min targets unchanged). | #387 |
| Region 4 story is a minimum until E15-6: chapter intro, level 1 and level 20 lines only. | #387 |
- Monster sheet: Souls progress bar removed (human 2026-12-06); level block shows cost row only. Rest of #486 (header, relic/talent slots, Histoire cards) in later parts.
- Team tutorial (E12-6): chain team_rows > team_elements > team_lineages, text-only, on the team tab once the team holds 5 monsters (fact `team_full`); one line per visit of the tab (engine rule: a talking step waits for the next visit). Synergies are the lineage bonuses at 2 and 4 plus the hidden links; no target highlight.
- Progression tutorials (E12-4): `first_awakening` (sheet, fact first_fragment) and `first_relic` (sheet, fact first_relic), one text-only line each, replayable from the Book. Talents skipped: no unlock exists in the game yet. Level-up already shipped in E12-1.
- Mode tutorials (E12-5): Well, Echo, Titan, chest and quests already had one (E12-1); added `leaderboard` (screen "leaderboard", text-only, first time it opens). Expeditions have no screen to guide, left out.
- Update notes (E10-69, human decision): the devlog layout stays (message list, lines grouped New / Improved / Fixed); only the content changed: all notes rewritten in vous, plain words, what the player can do and where, 25 words max (tested). No cards, Voir links, highlights or extra CSV columns.
- Forge and awakening shows (E10-68, part 1): one `ProgressionShow` overlay (anvil and hammer drawn in code, no new sprite), hooked on forge/re-forge and awaken; the core result is applied first. Max awakening = banner, gold stars, element confetti and a faint gold pillar (alpha 0.18, no flash); the forge burst is local to the anvil. SFX reuse hit/capture/ultimate, haptics 25-60 ms. Golden outline of max-awakened monsters on cards and the Kenney SFX are part 2.
- Max awakening outline (E10-68, part 2): a 3 px golden (GLOW) border on the Grimoire card and a golden frame on the sheet at 5 stars. Kenney SFX placeholders skipped: the show reuses the existing hit/capture/ultimate sounds.
| Story re-read, part 3 (E12-9): the Book list gets "Histoire" (under Prologue, hidden until a scene is read): one entry per level scene read, in campaign order, "Dunes 5 · avant le combat" / "· après la victoire"; an entry replays only the moments read (a first try plays chapter intro + Titan intro + level lines as one entry). The scene plays over the Book; back closes the scene first, then the list. Welcome and closing lines are tutorial, not listed. |
| Unified monster card, part 1 (E11-4): `MonsterCard` (ui/components) replaces the Grimoire cell and the Team card: element backdrop, sprite or silhouette, rarity frame (2 px, sheet colours; grey for a monster never met), element in the top-left corner (hidden when never met), "Niv. n ★ s" for an owned monster, "!" top right, golden outline at max awakening; each screen adds its lines (name and capture place; role, power, status). Grimoire cells 84 px wide with 1 px gaps (2 px pushed the right margin to 7); content 4 px from the edge; names wrap 8 px narrower than that unless one word needs the room (Hippocampe); the card draws only the two top element motifs, never one under the name. Rewards, captures, popups, chips and empty states are the next parts. |
| Currency pills (E11-6): the pills are already one component (`CurrencyChip`) everywhere; the Home top-bar pills get a 28 px "+" (compact fill, centred on the pill height, 8 px from its right end) going where the currency is earned (gold → campaign map, Écailles → daily quests, Éclats de Brume → Événements; `HomeScreen.EARN_PLACES`), and their tap tooltip gets two actions of the same width (132 px, centred), "Où en gagner" (same place) and "Livre" (currencies chapter). `InfoTooltip.add_action` adds such buttons. Pills elsewhere (market, quests, catch-up) keep only the tap. |
| Navigation and feedback, part 1 (E11-5): `Toast` (ui/components): one line over the bottom (96 px above the edge, 240 px wide), border green for saved, red for error, gold for reward; 1.8 s with 0.2 s fades (none with reduce motion), never takes a touch, a new one replaces the old. First uses: "Nom enregistré" after a rename, "Identifiant copié" (the Copier button no longer turns into "Copié !"). Back stack: a GUT walk checks header back = Android back for tabs, Réglages, Book (chapter → list → closed) and Profil; no mismatch found. Rare-resource confirmation stays the long press (GDD §8); leaderboards already show loading. |
| Book Histoire titles (#517): the list has a header per chapter ("Chapitre N · <region full name>"); an entry is named by its first moment read: "Ouverture du chapitre", "Le Titan", "Fin du chapitre", or the level scene title `dialogue.<level>_<before|after>.title` (20 short titles). A first try of level 1 reads "Ouverture du chapitre" (its first moment). No new patch note: the `story_reread` note already tells the chapter. |
| Marché locked tiles (#524): their title is 16 px (was 12, under the 13 px minimum), the smallest the Alagard title font reads at; a GUT checks no Marché label is under 13 px. |
| Home name tap (#522): the flat button over the player name is at least 48 px high (half above the line, never past the top of the screen, the rest below); the pills drawn after it keep their own taps where they overlap. |
| Readability pass (E11-8): `tools/captures/readability_pass.gd` opens Home, the four other tabs, the campaign map, Réglages and the Book at a given window size, saves captures (`docs/ui/readability/<size>/`) and lists buttons under 48 px, controls leaving the screen (outside scrolls) and labels under 13 px. Run at 320x568, 360x800 and 800x1280 (the tablet window is clamped to the screen height). Found: #522, #523, #524; the Jouer subtitle ellipsis is by design (#496). |
| Home pill tap targets (#523): the button takes the whole 48 px pill, margins included; the pill looks the same. |
| Reward rhythm, part 1 (E13-5): a missed capture tile shows its Fil du Destin as a thin bar under "Fil n/m"; a near miss (20 % or less of the way left, `RewardList.NEAR_MISS_SHARE`, display only) turns the count and the bar gold. The bonus chest every N wins is a reward change: asked on #528. |
| Unified components, part 2 (E11-4): `EmptyState` (48 px icon, one line, one action): Grimoire filters with no match ("Tout afficher" resets both), Team without monsters ("Partir à l'aventure" does what Jouer does). Leaderboard keeps its status line (no useful action). |
| Navigation and feedback, part 2 (E11-5): campaign map, quests, leaderboard and placement fade in like the tabs (0.15 s, no slide, none with reduce motion); Book and Profil keep their pop. Claiming one quest shows the gold toast "Récompense récupérée"; "Tout récupérer" keeps its summary line. |
| Next goal (E13-5, part 2): a gold line under the gains of a won campaign level, "Encore N niveaux pour terminer le chapitre C" (singular wording at 1), nothing once the chapter is done; Well and boss results have none. |
| New-player test (E12-8): the scripted walk restarts the app on a later state of the same tutorial progress for the late triggers; the human checklist is `docs/PLAYTEST.md`. |
| Unified components, part 4 (E11-4): `FilterChips` replaces the Grimoire and Team dropdowns, scrolled sideways, the chosen chip gold, "Tous" as the all chip. Grimoire: a captioned line for element and one for state. Team: one line, a "Tri : …" button that cycles the sorts, then the element and role chips (two lines hid the roster). The dropdown fit test (E10-59) goes with them. |
| Unified components, part 3 (E11-4): the capture card of the result shows the monster as a 72 px `MonsterCard` (rarity frame, element, no level, no touch); the full-screen capture reveal keeps its big portrait. |
| Unified components, part 5 (E11-4): `GamePopup` is the frame of the name (top, for the keyboard), expedition and update (bottom, under the thumb) and shop (centre) dialogs: same dim, margins, title, stacked buttons, the main one first and gold, two at most. The pause menu (three choices) and the sheets (letter, Book, Profil) are not dialogs and stay. |
| Region 4 art, part 1 (E15-5): the human's six sprites (one per element) set the region 4 ids: stone_troll rock, huginn_raven frost, sleipnir_steed storm, surtr_ember flame, ratatoskr sylve, jormungandr_coil tide (#504 asked to align). The `granite_forges` map and fight ground is dark granite blocks (84x40) with runes, lava veins, an anvil, braziers and runestones, ember motes. The Home path stays the twilight forest for every region (no per-region Home yet). |
| Monster sheet redo, header (E10-67, part 2): one card with the rarity as border and background wash, holding the arrows and sprite, chips for element, rarity, lineage and role, then the level pill, five awakening stars (unlit ones dark) and the power. |
| Region 4 art, part 2 (E15-5): the campaign map ground is the fight backdrop of the region (done with #504). Home takes the Forges colours while the next level is in `granite_forges` (same clearing and path: basalt pillars with ember seams, rubble, embers, a red sky); other regions keep the forest. |
| Update gate rules (E9-30, part 1): a pack is chosen only with the same `engine` string, an https address and a 64-hex SHA-256, else the APK; a newer build with neither counts as no answer. Offline grace: same build confirmed less than 24 h ago, and the clock never earlier than the latest time seen. A pack is loaded only if newer than the installed build, same engine, hash intact. |
| Region names (#542): the map tabs show the short names (the title under them has the full one); Home's Play shows the full name when it fits, else the short one. |
| Monster sheet redo, Histoire (E10-67, part 3): each section is a card with a 48 px "+ / -" header; the tale is open for an owned monster, "Où le capturer" otherwise; a new visit or monster folds them back. |
| Content pack in CI (E9-30, part 2): `engine` = Godot version + hash of the installer plugin, `export_presets.cfg` (version lines aside) and `project.godot` (`.github/scripts/engine_id.sh`), so a change of any of them takes the APK; `mythlings.pck` and its SHA-256 are published beside the APK. |
| Monster sheet redo, relics and talents (E10-67, part 4): the sheet shows the two relic slots ("+" when empty) and the three tiers (talent, "Choisir", or the level needed, dimmed) in place of two buttons; a tap opens the existing panel on that slot or tier. |
| Content pack at boot (E9-30, part 3a): `PackBoot` autoload, test builds only, loads `user://update/mythlings.pck` and reloads translations; a pack that did not reach the game last launch is removed. |
| Unique relics (E13-8): a unique takes one of the two relic slots as `{"unique": id}` (C3 v9, C1 v5); one per monster, one copy owned (`uniques`), on one monster at a time; effects use existing events with cause `"relic"`. | #392 |
| Monster sheet redo, skill cards (E10-67, part 6): flat like the other blocks; only an ultimate keeps its gold frame and glow (the Book shows the same cards). |
| Smaller test APK (E9-30, part 4): exported with the release template, signed with the same fixed key; native libraries compressed; `tests/`, `docs/`, `tools/` and GUT left out. The file keeps the name `mythlings-debug.apk` that installed builds know. |
| Monster sheet redo, level and awakening (E10-67, part 5): two cards; the awakening one has its stars, a bar for fragments and for essences, and the next star's gain. The level card has no title (its button says it) to keep it above the fold. |
| Christmas theme (E10-70): the date is the game day (Paris, 04:00) of the server time, so it switches at 04:00; hats sit on the top visible pixel of each frame, `season_hats.csv` lowers or shifts some and hides them on Stribog, Hydra, Zmey, Bennu and Jörmungand; the snow trim runs along the top edge of Home. | #545 |
| Chapter 4 story (E15-6): scenes after 5, before and after 10 and after 15, like chapter 3 (speakers Huginn, a draugr, Ratatosk); level 15 tells that the Mist has a name, Léthé, and is itself a tale nobody told. | #389 |
| Fight speed: max x3 (human, 2026-12-12; #563 had removed x4 and set x2); a stored x4 loads as x3. | #563, #613 |
| Patch notes (#571): one file per note in `data/patch_notes/`, read sorted by date then id; `strings.csv` and `DECISIONS.md` merge by union. | #571 |
| Unique relics, core (E13-8): one for each of the six triangle elements, wearable by any monster; effects are existing unit bonuses (lifesteal 15 %, heal +25 %, start shield 15 % HP, first hit cancelled, +30 start energy, first stun dodged); equipping moves it from its wearer; a forged relic it replaces is refunded in gold (forge + levels); unequipping is free; no team power. Inputs are version 5 only when a unique is worn. | #392 |
| Unique relic price: 60 Mist Shards each (`unique_relics.csv`), six effects and gold refund of the replaced forged relic: approved by the human (2026-12-11). | #392 |
| Mist Shards for Hollows: later story. | #392 |
| Cloud save (E14-10): a server row this device did not write is never replaced without the prompt ("Charger" / "Garder celle-ci"); closing it asks again at the next launch or resume, nothing is sent meanwhile; a row from a newer game is left alone; client cap 512 KB, server check 1 MB of jsonb text. | #553 |
| Public profile popup (E6-43): closed by "Fermer", a tap outside or back; the team is the profile snapshot with current levels and stars; published at launch, resume and before a leaderboard, only when changed; the title and Arena grade stay hidden until #559 and #558. | #560 |
| Account email (E14-11): the email is proven with a code typed in the game (no deep link or web page); linking is two steps (email, then code and password), so the anonymous user id is kept. | #554 |
| Account email: signing in takes the account's name and avatar and offers its cloud save; signing out or deleting keeps the phone's progress under a new anonymous account; the reminder shows once, from Storyteller Rank 10. | #554 |
| Unique relics UI (E13-8b): the relic panel has one "Relique unique" button listing the owned ones (who wears each, gold refunded); equipping is a single tap since it can be undone at no cost. | #569 |
| Storyteller gear (E16): the Storyteller wears 5 crafted slots (Hat, Robe, Cape, Boots, Grimoire) that boost the whole fight team; gear is crafted, never dropped, no randomness; a secondary boost (about +20 % team power fully maxed) next to monsters. Source: human, 2026-12-11. | #587 |
| Gear slots: every item of a slot gives the same main stat (Attack, HP, Defence, Speed, Skill power); each of the 3 models per slot adds one unique stat from Rare up; 15 models x 5 rarities = 75 items. Source: human, 2026-12-11. | #587 |
| Gear numbers (starting values in data, E16-8 may retune): main 1 to 5 % by rarity plus 0.2 % per forge level up to +10 (Boots scale 0.5); unique 2 / 4 / 6 / 8 % from Rare; forge milestones at +5 and +10. Source: human, 2026-12-11. | #587 |
| Gear crafting: craft Common at the Atelier (gold, Cloth, Mist Thread, fixed recipe), fuse 3 identical into the next rarity (keeps the highest forge level, refunds the other levels in gold), forge +0 to +10 with gold and Cloth, recycle a surplus for less than its cost, collection rewards on the first craft or fusion of each item. Source: human, 2026-12-11. | #587 |
| Gear materials: Cloth (Étoffe) from campaign, expeditions and sweeps; Mist Thread (Fil de Brume) from Well, Titan, Arena and Echo. Source: human, 2026-12-11. | #587 |
| Gear modes: bonus on in Campaign, Well, Titan, Echo and Arena; off in Balanced modes; Arena defense is its own team set in the Arena screen with the owner's bonus at upload. Source: human, 2026-12-11. | #587 |
| Conteur tab replaces the Team tab; the main team is edited in the pre-fight placement. Source: human, 2026-12-11. | #587 |
| E16-1 details (agent): recipes start flat at 400 gold, 8 Cloth, 2 Mist Thread for every model; recycle gives about 40 % of the crafting value of the rarity (3 Commons per Rare); collection rewards grow with rarity and Legendary and Mythic give the looks `gilded` and `starlit`; flat unique values (start energy 5 / 10 / 15 / 20) replace %; slot id `hat` etc. as keys, French names in `gear.*` strings. | #587 |
| Account redesign (E10-70): one filled button per step right under its fields; the other actions are small text links below it (a framed "Se déconnecter" on the linked status), then the way out ("Annuler" on field steps, "Fermer" on the status, "Plus tard" on the reminder); the linked status has no filled button; "Supprimer mon compte" is the last line, red, only when linked, and still opens the confirmation step. An unlinked player sees no delete link. | #586 |
| Profile redesign (E10-69): the worn title is a chip "Titre : X" with an edit icon (never "Aucun titre": "Choisir un titre" when none); it opens a bottom sheet with "x / 9 débloqués", the worn title checked and marked "Porté", owned titles first, locked ones with a lock, their goal and progress ("5 / 20") from `Titles.progress`; "Ne porter aucun titre" is the first row; the sheet stays open after wearing; closes by "Fermer", a tap outside or back. | #585 |
| The "Nouveau titre" toast is tappable (`Toast.show_on(..., on_tap)`) and opens the profile with the title sheet; other toasts still take no touch. | #585 |
| Unlinked delete (E10-70 follow-up): an anonymous player with an online identity (`AccountLink.has_identity()`) sees a small red "Supprimer mes données" last on the account status; it opens the same confirmation step with its own text (online scores and profile erased, the game stays on the phone); hidden without a session. | #606 |
| C1 v6 (E16-3): the Storyteller bonus is a top-level `storyteller` key with a bonus per side, in per mille integers, applied after all other stat bonuses at spawn; `milestones` is display only; effects roll the `Rng` in event order and only when their value is above 0; new optional event keys `crit`, `dodged`, `counter` and cause `"gear"` keep the log at version 1. | #589 |
| C3 v11 (E16-2): materials ids are `cloth` and `mist_thread` (French "Étoffe", "Fil de Brume"); items are named `<model>:<rarity>:<plus>`; a worn item is one unit inside its stack and is not available to fuse or recycle; `arena_defense` starts as a copy of `team` on migration; `get_storyteller_bonus()` is derived, never stored; the fixture moves to v11 with the code PR (E16-5). | #588 |
| Forced update screen (E9-30, part 3b): one blocking popup (checking, "Pas de connexion", download that starts alone, restart or installer); Android back leaves the app; a build seen outdated loses its offline grace; a pack already installed that did not make the game current is replaced by the APK path. |
| Fusion uses the highest forged item (level kept) plus the two lowest, never the worn one; the forge gold of the two is refunded. | #591 |
| Recycling a forged item gives its materials and its forge gold back (Cloth spent forging is lost). Forging a stack that holds the worn item forges the worn one. | #591 |
| Forge milestones add to the main stat only (times the slot scale), both at +10. | #591 |
| Team power with gear: main stats applied to HP/ATK/DEF/SPD, plus `balance.csv` `gear_power_*` weights for skill power and unique effects (full Mythic +10 about +20 %). | #591 |
| Gear preview of a craft, fusion or forge compares with the made item worn. Looks: `default` plus those of the collection rewards; base looks come with E16-12. | #591 |
| `cloth` and `mist_thread` are `PlayerState.MATERIALS`, not `CURRENCIES`, until the screens have their icons (E16-7). Slot fit of a worn item is checked by `StorytellerGear`, not by the save validation. | #591 |
| Conteur sprite (E16-12): the default look (`base_default_south`) for everyone; a worn item is drawn only once `<slot>_<model>.png` exists (placeholders only in captures); items are painted with three magenta keys that a shader swaps per rarity; other base looks wait for their art. Spec: `docs/ART_CONTEUR.md`. | #598 |
| Conteur breathing is done in code on a 1-frame base: the whole doll stretches 3 % and rises 1 art pixel over 2.5 s, feet as pivot, off with reduce motion; idle art is 1 frame per base and item. | #598; Human, 2026-12-12 |
| Gear materials (E16-7, start values, retuned in E16-8): Cloth 3 for a first campaign win, 1 for a later win or sweep, 1 per claimed quest, 1 per 2 h of expedition (only with a bench); Mist Thread 1 per Well floor (+5 on a Guardian), 1 per Echo attempt, Titan rank 30/25/20/15/10/5. Arena rewards come with the Arena. | #593 |
| `cloth` and `mist_thread` are now in `PlayerState.CURRENCIES` (icons and glossary added), no longer apart as `MATERIALS`. | #593 |
| C5 v2 (E16-4): the Arena defense is `arena_defense`, uploaded with the owner's Storyteller bonus (C1 v6) when it or the gear changes (once a day at least); `team_power` excludes the bonus; the attacker uses their current bonus; the server checks the bonus shape only. | #590 |
| Gear in fights (E16-6): a counter-attack answers basic attacks of melee roles (Guardian, Blade, Stalker) that dealt a hit, whoever counters; status resist only rolls for statuses from the other side; heal bonus applies to every heal received; dodge rolls before crit; skill power raises ultimate damage and heals, not shields. | #592 |
| Gear balance start values: critical hit x1.5 (`crit_damage_multiplier`), gear regeneration every 5 s (`gear_regen_seconds`), retuned in E16-8. Team power includes the worn gear by default (leaderboards, profile, Well and Titan submissions); Balanced Titan none. | #592 |
| Home Conteur (E16-15): behind the team, casts 0.8 s after Home shows, then every 15-20 s; glow takes the best rarity worn; still glow with reduce motion. The rarity aura of #626 comes with #626. | #601 |
| Conteur tab (E16-9): it takes the Équipe tab's place; the team screen opens from its "Équipe" button until E16-11. Atelier, "Améliorer" and the fusion / craft "!" come with E16-10. | #595 |
| Grimoire tabs: "Capturés" (default) and "Tous"; the state chips are gone, element chips stay in both; the region completion button only shows in "Tous". | #638 |
| Picker element chips: round icons, the chosen one ringed in the element colour, others dimmed; a 0.5 s hold shows the name (tooltips do not show on a phone). | #645 |
| Veille (#639): the fight is hidden, not skipped, so the farming pace is the same as when watched; entered from the result screen or after 60 s without a touch (setting, on by default); gains show Gold, Souls and Cloth. | #639 |
| E16-8: Echo gives 2 Mist Thread per attempt (full Mythic +10 in 4 months in the sim); enemy levels unchanged, gear costs unchanged. The sim assumes top 25 % Titan, 10 Well floors day 1 then 1 a day (`sim_well_floors_*`). | #594 |
| E16-8: recipes 300 gold / 18 Cloth / 2 Mist Thread, forge Cloth doubled, first Common reward 25 Cloth, Echo 2 Mist Thread per attempt; enemy levels unchanged (human, 2026-12-12). Full Mythic +10 lands day 144 in the sim. The sim assumes top 25 % Titan, 10 Well floors day 1 then 1 a day (`sim_well_floors_*`). | #594 |
| Team tab removed (E16-11): the main team is edited in the placement screen in save mode ("Enregistrer", no fight), opened by a Home "Équipe" entry (left menu, under Quêtes) and by the Conteur "Équipe" button; both come back to where they started. A tired Titan monster is left out of the grid and replaced with "+" in the same placement (replaces the Team tab round trip of #204). The forced tutorial step `first_team` points at the Home entry; the team lessons (`team_full`) show in the save-mode placement. The expedition popup says the monsters outside the team go on expeditions. Not kept from the old tab: the sortable card list and its "!" badges (the Grimoire has them). | #597 |
| Atelier (E16-10): every action is previewed (stats before and after, team power gain) then confirmed; collection rewards are given automatically, so the book only shows them; missing Mist Thread leads to the Modes tab, Gold and Cloth to Home; the Atelier button shows "!" when a fusion is possible. | #596 |
| Monster sprites (#631): first idle frame, centred on column 24, feet on row 44 (a drawing too tall stays whole); portraits too, scaled from the ground line; avatars stay centred both ways. `hover_px` 3 for tide_sprite, lantern_wisp, bennu_phoenix, stribog_gust. | #631 |
