# Side games

| Decision | Source |
| --- | --- |
| `side_games` (C3 v13): the mine keeps picks and tools across weeks; found Book pages are stored in `side_games.pages`; values the core can recompute (modifier, unlocked plots) are not stored. | #654 |
| Mine: the bottom chest (middle of the bottom row) stays sealed until `chest_seal` cells are open (64: day 6-7), approved in #682. | #655 |
| Mine: dynamite and drill need a diggable target cell, the lantern a diggable or opened one; tools cost no pick; a clock set back gives no picks. | #655 |
| Mine: the hidden page is `mine_01`..`mine_08` (`page_count`), by week number. | #655 |
| Challenge: a turn is a started second of the fight; the bonus needs fewer turns than `target_turns` and can be earned after the reward. | #657 |
| Challenge: the day picks the row in turn (14-day cycle) and the fight seed is the row, so a solution stays valid. Level 20, 2 stars, no unlock rank in the core. | #657 |
| Challenge: 2 cloth a day, 1 awakening shard one day in 7, bonus 1 mist thread; the starting placement (table order) always loses. | #657 |
