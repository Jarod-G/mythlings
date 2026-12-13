# Side games

| Decision | Source |
| --- | --- |
| `side_games` (C3 v13): the mine keeps picks and tools across weeks; found Book pages are stored in `side_games.pages`; values the core can recompute (modifier, unlocked plots) are not stored. | #654 |
| Mine: the bottom chest (middle of the bottom row) stays sealed until `chest_seal` cells are open (64: day 6-7), pending https://github.com/Jarod-G/mythlings/issues/682. | #655 |
| Mine: dynamite and drill need a diggable target cell, the lantern a diggable or opened one; tools cost no pick; a clock set back gives no picks. | #655 |
| Mine: the hidden page is `mine_01`..`mine_08` (`page_count`), by week number. | #655 |
