# Side games

| Decision | Source |
| --- | --- |
| `side_games` (C3 v13): the mine keeps picks and tools across weeks; found Book pages are stored in `side_games.pages`; values the core can recompute (modifier, unlocked plots) are not stored. | #654 |
| Mine: the bottom chest (middle of the bottom row) stays sealed until `chest_seal` cells are open (64: day 6-7), approved in #682. | #655 |
| Fishing: the gauge goes up and down (900 ms each way); one target per cast, seeded by day and cast; zones of 30 / 90 / 200 per mille give perfect / good / common. | #659 |
| Fishing: common gives cloth, good gold or one of 4 Book pages (`fish_01`..`fish_04`, with 50 gold), perfect 1 awakening shard or 1 mist thread; a miss gives nothing. | #659 |
| Mine: dynamite and drill need a diggable target cell, the lantern a diggable or opened one; tools cost no pick; a clock set back gives no picks. | #655 |
| Lost Echoes: modifiers in turn are commons and rares only, no guardian, five different elements, no support. No team of 3 (C1 needs 5 units), no single element (too few monsters). | #663 |
| Lost Echoes: floor levels 5 to 60; even floors up to 8 pay gold, odd ones cloth, floor 10 is the chest (500 gold, 1 mist thread, 1 awakening shard). The fight seed is the week and floor. | #663 |
| Mine: the hidden page is `mine_01`..`mine_08` (`page_count`), by week number. | #655 |
| Race: score = base speed (level and stars change nothing) + course bonus (element +15, role +5, +10 for guardians); a tie goes to the player; replaced by #733. | #665 |
| Race: bet 0 to 200 gold, payout rounded down; rivals and course are seeded by the game day, the course is drawn among 7. | #665 |
| Challenge: a turn is a started second of the fight; the bonus needs fewer turns than `target_turns` and can be earned after the reward. | #657 |
| Challenge: the day picks the row in turn (14-day cycle) and the fight seed is the row, so a solution stays valid. Level 20, 2 stars, no unlock rank in the core. | #657 |
| Challenge: 2 cloth a day, 1 awakening shard one day in 7, bonus 1 mist thread; the starting placement (table order) always loses. | #657 |
| Garden: sun bulb 2 h, 50 gold gives 120 gold; silk reed 6 h, 150 gold gives 4 cloth; mist lily 12 h, 6 cloth gives 1 mist thread. | #661 |
| Garden: harvest frees the plot; like expeditions, a clock behind the planting counts as no time, and no server time is checked yet. | #661 |
| Challenge screen: card order 2 in Jour (art `nav_team`); tap an enemy to read its skills; placement holds only the imposed five; the result shows turns vs target, Continue returns to the screen. The Jour tab now scrolls (5 cards). | #658 |
- Race screen (#666): card in Jour, order 6, open to every player; slider by steps of 10 up to the cap and the gold owned; the rivals show on the starting lanes with their speed; "speed" shown is the course score; reduced motion shows the arrival at once.
- Race screen (#666): player-facing name "La Grande Course" (the game never says "Mythling", `test_vocabulary.gd`).

- Lost echoes screen (#664): the placement starts from the saved team; forbidden monsters are greyed with "Trop rare" or "Rôle interdit". The "distinct elements" rule is checked at "Combattre", with a notice on the placement.
- Lost echoes screen (#664): the card is open to every player, like the Défi du Conteur; the "+" sheet and Auto follow the same greying.
- Race luck (#733): each runner adds 0 to 90 (`luck_cap`), seeded by day, runner side and monster; a tie still goes to the player. 90 is above the widest score gap, so no bet is a sure gain.
- Race odds (#733): 500 / 250 / 100 %; simulated average return of the best owned monster stays 2.5 to 3 times the bet, as before.
- Race chances (#733): computed over every possible luck instead of a separate seed, so they cannot reveal the result. A race run before the update keeps its placing.
| La Grande Course scene (#731): the picture is 24 px up; overtakes are drawn from the day and the runner picked (anyone may lead halfway), gaps opening near the line; odd lanes start a little further and tall sprites are shrunk, the player's runner drawn over the others; 4 s for the winner, 0.25 s a placing; runner and start share a row. | #731 |
| La Pêche scene (#717): the picture is drawn 64 px up so the pier and float clear the panel; the hint hides while it repeats the button. | #717 |
| Le Jardin scene (#718): beds sit on the picture, anchored top and centred; the message bubble is hidden until there is something to say and cleared on reopening. | #718 |
| Échos perdus scene (#732): the tower takes the whole width; enemies taller than 70 px are shrunk so they stay on their floor; the plate sits on the balcony edge. | #732 |
| Fishing levels: a hit always bites; good and common releases share the odds, perfect multiplies epic and legendary by 1.5 (taken from common). Level n to n+1 costs 6 + 2(n-1) experience (level 20 in about 63 days of an average player). | #966 |
| Fishing rewards: common 2 cloth or 100 gold, rare 150 gold and a Book page, epic 1 awakening shard or mist thread, legendary 5 awakening shards. Balanced at cloth 50, shard and thread 300 gold. | #966 |
| Fishing strike (replaces the gauge of #659): bite after 1.5 to 3.5 s, strike within 400 / 800 / 1600 ms for perfect / good / common. Too early or too late spends the cast, as a miss did; leaving the screen before the strike spends nothing. | #967 |
| Fishing: a tap casts at the nearest shadow (the button at the middle one); the fish does not depend on the shadow. The companion is the first monster of the saved team. The catch is shown after the fight. | #967 |
| Fishing bar (human, 2026-12-29; replaces the five pull taps and "the catch is paid at the strike"): the strike spends the cast, the fish is paid only once the bar is won; an escape, or leaving the screen during the fight, gives nothing. Values in `economy.csv` `fishing_bar_*`. | #994 |
| Fishing bar details: a tap sets the marker's upward speed; the zone keeps 6 % off the floor; the rod bends more as the zone is small; the first-time line shows until a first fish is landed. | #994 |
| Assumed win rates 95 / 85 / 70 / 55 % (`sim_fishing_win_*`); rare gold 150 to 175 and legendary shards 5 to 9 keep the day's income within 5 % of before. Escapes give no experience. | #994 |
- Fishing and mine art (Jarod, 29/12, one ElevenLabs sheet): the Conteur has one picture a moment with his rod (`angler_*`), the line starts at its tip; the float and the splash are pictures. Mine: rock, cracked rock where one can dig, studded hard rock, hollow; gold, cloth, thread and shards are crystals with a face.
