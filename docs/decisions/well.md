# Well

| Decision | Source |
| --- | --- |
| Well enemy levels rise in straight lines (floor 5 to 20 to 50) so the 45 min profile clears floor 20 on day 6 and floor 50 on day 30; floors 1-5 unchanged. | #419 |
| 50 floors, each a placement puzzle: its fight seed is the floor number, so a placement always gives the same result. Reference winning teams (equal level) live in `tests/fixtures/well/`, not in the game data. | #28 |
| A Well win is applied as one change; campaign and Well share `EnemyTeam` for the enemy cells. | #28 |
| Accepted (in data, tunable): every 10th floor has a Guardian, gives 100 x floor gold, floor Mist Shards and one capture roll of its legendary; other floors give nothing; a cleared floor cannot be replayed; the player fights with their own upgrades. | #28; Reviewer, #143 |
| Each won floor is submitted with `attempts` 1 (the Well counts no tries). At launch, a best floor above the server's rank is sent once with the saved team (5 monsters), seed = floor. | #269 |