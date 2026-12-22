# Titan

| Decision | Source |
| --- | --- |
| One row of `titans.csv` per ISO week of the game day, in order; the seed is the week number; the boss stands front centre. Unused attempts carry over, also across weeks, up to 6; a day before the last attempt is refused. | #173; Reviewer, #174 |
| Titans start at level 25, 60000 HP, 300 ATK, 250 DEF, tunable in data after playtests. | Reviewer, #174 |
| `mode_teams` (C3 v12): modes are a core const (`titan` for Free and Balanced, `echo`); unowned units and unknown modes are dropped on load. | #650 |
| Mode teams: while the saved Titan team holds an exhausted monster, the team confirmed with a swap is not saved, so the rested monster is still there. A team is saved only when the attempt starts. | #651 |
