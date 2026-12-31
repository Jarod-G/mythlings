# Campaign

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
| Star chests (#806): `region_chests.csv`, three per region at 20, 40 and 60 stars; the audit opens them; the economy simulator does not play stars (their 40 Cloth in all moves the casual profile by one day at most). | #806 |
| Storyteller on the map: 48x48, right of the level when clear of every level, else left, moved up to 24 px up or down when both sides touch one. | #927 |
| Region Titan on the map: Dunes `cinder_titan`, Archipel `titan_tide`, Forêt `titan_sylve`, Forges `titan_rock`; an unbeaten one opens the bottom panel, a beaten one the level panel (sweep, auto); the chooser plate is a fourth line of the card. | #899 |
| Guardian record (#871): the day is the game day; the trophy card reads « le 12 décembre » (no year) and hides the last-blow line when no player monster gave it. | #871 |
| Auto pause (#1021): the counter is "Combat n / 15", then "16 / 30" after "Continuer" (one running total). The pause takes effect when the 15th result shows: sound `heal` and one short vibration, screen released, map and next-level buttons hidden until "Continuer" or "Arrêter"; no veille dimming meanwhile. In veille the touch only wakes on that choice. The phone falling asleep at the pause ends the run (gains are already saved). | #1021 |
| Level rules (#1041): `level_rules.csv` is `id` (the level), `rule`, `value`, `enemy_level` (the level with the rule). Hidden enemy = the last one of the level's team. Levels chosen among those where placement decides (dunes 12, 15, 16, 19; archipelago 6, 11, 14, 17; forest 5, 9, 12, 17; forges 5, 7, 8, 9). | #1041 |
| Bridge: the team saved for mode `bridge`, else the first 3 of the saved team, so auto and sweep keep working; the screen is #1042. | #1041 |
| "Team of the right level" is the reference team per region of `LevelRuleCheck` at the level without the rule; `tools/sim/run_level_rules.gd` checks all 16 (the tests only the 3 teaching ones). The economy simulator farms on `base_level`, the level without the rule. | #1041 |
| The rules stay off (`level_rules_on` 0 in `balance.csv`) until #1042 shows them; the tests and the sim turn them on. | review of #1068 |
