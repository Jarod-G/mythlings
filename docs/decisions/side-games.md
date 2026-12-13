# Side games

| Decision | Source |
| --- | --- |
| `side_games` (C3 v13): the mine keeps picks and tools across weeks; found Book pages are stored in `side_games.pages`; values the core can recompute (modifier, unlocked plots) are not stored. | #654 |
| Mine: the bottom chest (middle of the bottom row) stays sealed until `chest_seal` cells are open (64: day 6-7), pending https://github.com/Jarod-G/mythlings/issues/682. | #655 |
| Mine: dynamite and drill need a diggable target cell, the lantern a diggable or opened one; tools cost no pick; a clock set back gives no picks. | #655 |
| Lost Echoes: modifiers in turn are commons and rares only, no guardian, five different elements, no support. No team of 3 (C1 needs 5 units), no single element (too few monsters). | #663 |
| Lost Echoes: floor levels 5 to 60; even floors up to 8 pay gold, odd ones cloth, floor 10 is the chest (500 gold, 1 mist thread, 1 awakening shard). The fight seed is the week and floor. | #663 |
| Mine: the hidden page is `mine_01`..`mine_08` (`page_count`), by week number. | #655 |
