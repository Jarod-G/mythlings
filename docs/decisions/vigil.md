# Vigil (La Veillée)

| Decision | Source |
| --- | --- |
| Opens once the 10th campaign level is won (`vigil_open_level`); not in `mode_unlocks`, which only knows rank and chapter. | #1039 |
| The 8 enemy teams are campaign teams of the open regions (7 distinct non-Guardian ones with 4+ enemies, then a Guardian), drawn at the start and saved. Average team level is taken at the start. | #1039 |
| Enemy level: average - 5, + 2.5 per fight, + 3 on the boss: powers snowball, so the run starts below the team and ends above it. `tools/sim/run_vigil.gd`: 35 to 43 % of runs finished, no power above 55 % of the wins. | #1039 |
| "Finished run" = boss beaten; only that one gets the daily triple (on everything the run paid). A defeat keeps what the won fights paid. | #1039 |
| Rewards per won fight: 0.6 x gold and Souls of the best campaign level won (boss 1.2), 1 fragment of one monster met: a whole run pays 5.4 campaign wins in 8 fights. No Cloth, no Wind of the Ancients, no daily quests or friendship; duos seen are recorded. | #1039 |
| The Storyteller gear bonus applies. A monster's level, stars, relics and talents are read at each fight. | #1039 |
| Powers: a team power is offered only to a team that meets it; "Trois Flammes" burns every 5 s. `war_cry` stays below 25 energy so casts cannot loop. | #1039 |
