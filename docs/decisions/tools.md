# Tools

| Decision | Source |
| --- | --- |
| Mass simulator: JSON spec of matchups and seeds in, one CSV row per fight out; it stops at the first invalid fight and leaves no file. | #21 |
| Simulator damage per monster = HP + shields removed from others, overkill excluded (same rule as the boss score). | #21 |
| Balance report: random teams of 5 at level 30 with no upgrade, front row by role, each matchup played from both sides, a time-out counts half; impact = win rate with minus without; boss damage per fight against every boss. The command lives in `tools/balance/`. | #29 |
| Economy simulator: team of five commons, 19 on the bench, 1.5 min per fight, targets 75-105, 120-150 and 210-240 days; power = team budget without kits over fully upgraded, talents excluded; captures at their expected rate. | #30 |
| Team search: genetic search of monsters, cells and orders at level 30, fixed fight seed, scored on boss damage, for every Titan and affix. It runs on the core engine (the E9-1 simulator wraps it but takes no affix). Balance finding in #193. | #48 |