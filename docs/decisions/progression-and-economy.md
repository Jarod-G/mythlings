# Progression and economy

| Decision | Source |
| --- | --- |
| XP per level = 100 × 1.12^n; gold per level = 20 × 1.136^n (was 1.12^n, retuned on #371 so that the three profiles reach 95 % power on target). Level-ups are paid by the player (XP + gold), never automatic. | Human, #22; #86; #371 |
| A new player starts with no resources. `economy.csv` holds only values the GDD states (the sample `starting_gold` and gem entries are gone). To revisit with the economy simulator (E9-3). | #25; Reviewer, #96 |
| Credits and spends refuse amounts <= 0 and unknown ids; a spend above the balance changes nothing. | #25 |
| Storyteller XP = team XP earned on each win + quest rewards; XP from expeditions or fragments gives none. Rank r needs 200 × 1.10^r. | Human, #22; #86 |
| Max monster level = min(weekly cap, 10 + rank). The rank cap is a safety net, kept as is. | Human, #22 |
| Level cap (#890) = max(server or launch cap, 30 + `level_cap_titan_step` × region Titans beaten), at most 60, read from campaign stars on each region's level 20 (`Leveling.cap_for`); 10 + rank still applies. The catch-up level discount follows this cap. The balance audit buys the levels its Titan wins open; the pacing check does not (optional levels: a player who spends everything on them reaches 95 % power later). | Human, #890 |
| The "Niveau max" button now says why: the Titan to beat (tap: that level, or its map while locked), the Rank needed, next Monday's cap, or the top. | #890 |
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
| Defeat result (campaign only): "recommended power" is the team power of the level's enemies; tips are the lowest team monster that can level, a craft for a slot with no item, an owned counter-element left out. "Rejouer" fights the level again with the same team; "Revoir" stays. | #703 |
| Team level up (#898): sheet opens on +1 (no spending everything by accident); it levels the monsters on the grid; a plan cut by Souls or gold stops at the first level it cannot pay. | #898 |
| Sheet totals: plates only for an owned monster; Souls are earned in the campaign ("Où en gagner"). | #902 |
| Level and retry after a defeat (#916): as the mockup, "Revoir" and the level line give their room to the offer; the Well gets the power card and the offer, no other tips. "Still short" under 80 % (`DefeatTips.SHORT_SHARE`). | #916 |
