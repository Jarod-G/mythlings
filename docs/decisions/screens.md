# Screens

| Decision | Source |
| --- | --- |
| The whole game sits inside the safe area, at most 420 wide and centred; the margins show the plain background color. A tall phone (height at least 1.9 widths) keeps 12 px more at the bottom for its rounded corners. | #310 |
| Under 660 px of height the placement is compact: 90 px cells (100 above), narrow margins. | #310, #874 |
| Placement on the ground (#874): the enemy rows mirror ours (their back row on top), one row takes one line; an enemy sheet lists passive and ultimate (a plain attack without any); "Retour" is a round arrow of the top line; the orders sheet covers the lower grid; the card follows the selected monster, else the link just woken; a hint shows only when no link is active. | #874 |
| Ligatures are off on the pixel font (its import settings): its ligature glyphs render wrong. | #136 |
| The result screen appears 1 s after the last event, so the final KO stays visible; outcome texts reuse the `ui.combat.result.*` keys. | #17 |
| "Skip to result" shows on a replay only after that fight was won on the same screen; a new input resets it. Keeping it across sessions belongs to the save (M2). | #17 |
| #772: the profile stops above the navigation bar and a tab leaves it; days played is the subtitle; tile captions shortened so that the screen needs no scrolling; "à quoi sert un titre" moved into the title sheet; only camp.png (the shelter stages are #780). | #772 |
| Camp stages at ranks 1, 15, 35 (kept: ranks are not a `check_pacing` target). The next one is named under the rank bar; the growth seen is a device setting (`StorySeen`, scene "camp"); the popup shows a strip of the camp. | #780 |
| Rank sheet (#937): the Titan cap button now opens the sheet, then the map. Ways: the day's unclaimed quests, the sweeps left on the best 3 star level, the next level. Chapter locks keep their line. | #937 |
