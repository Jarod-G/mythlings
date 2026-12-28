# Grimoire

| Decision | Source |
| --- | --- |
| Monsters are listed by element, then rarity. A monster is owned, seen (not owned, Thread of Fate above 0) or unknown; an unknown one shows "???" instead of its name (replaces "names always show" of #37). | #37, #218 |
| Completion = owned share, per region (its campaign captures) and per element; a hidden link shows on a sheet once both monsters are owned; skills show their text and the ultimate its energy cost (no cooldown exists; replaces the hold to read of #37). | #218 |
| A monster not owned shows its silhouette, element, rarity, lineage, role and Thread of Fate; stats, skills and Grimoire text stay hidden. | #37 |
| Stats on a sheet are the monster's current ones (level, awakening, relics, stat talents), computed by the core in fight order. | #37 |
| A skill's description shows when its button is held; a monster without a Grimoire text yet shows a blank page line. | #37 |
| Numbers are exact below 10 000, then rounded to one decimal with k, M, B. | #37 |
| The sheet shows the description as a subtitle under the name and the Grimoire entry in the body, both only once owned. | #156 || Rare colours and claimed region rewards are saved in the player state (C3 v14, §8). The two monster keys may be missing in a save and read as `false`; unknown regions or percent steps are kept and ignored. | #734 |
| The rare colours roll has its own seed (generator state, monster, fragments), so capture results and fight seeds are the same as before. A capture that unlocks them shows them; `set_rare_shown` switches back. | #735 |
| #702: sort cycles on one button (Rareté by default, rarest first; Niveau; Nom), monsters never met always last; the discovery bar counts met or captured; element completion moved into the "Régions" panel since the filters are icons only. | #702 |
| #702 review: the library is the header only (144 px); "Tri" and "Régions" sit under the grid so that the cards start where the mockup has them; the discovery count reads "5 / 36" at the end of the bar. | #702 |
| Sort menu: Rareté, Niveau, Puissance, Nom, the current one with a dot; "Puiss. n" replaces the level only in the power order, where monsters not captured come last. | #785 |
| Rare colours are dyed at runtime (cached) from the usual sprite. Enemies, bosses, other players and imposed lists keep the usual ones (`usual_colours`). | #736 |
| A duplicate capture that unlocks them is revealed like a new one. The second sound is the level-up one; with reduced motion, no sparkles. | #736 |
| The sheet switch and the "Chromatiques n / total" counter show on the Grimoire; the switch only once unlocked. | #736 |
| A row may tint greys and whites (`tint_hue`, `tint_strength`) for a monster that is mostly white (Yuki-onna); outlines never change. | #736 |
| Region steps pay écailles and awakening shards, 110 and 8 per region in all; one-time and not in the pacing simulation. | #739 |
| "Régions" (both tabs) opens one card per region: a bar with a chest on each step (`mine_chest`), claimed by a tap, described otherwise; element completion under the cards. The 100 % title `keeper_<region>` is met once that step is claimed. | #739 |
| Weekly hunt (#793): weeks start Monday 04:00 Paris; a round shuffles every monster the campaign gives; the card opens the furthest open level giving it; done once the colours are unlocked; no "À faire" badge. | #793 |
| #850 sheet: the level and awakening buttons, the next level gain and the awakening card are on the Stats tab only (under the slots, scroll on a short screen); Compétences keeps the skills and the rare colours switch; amber selected tab; element, role, lineage and rarity chips at the top of Histoire; slot words are tooltips; only the price (not the purse) on the buttons. | #850 |
- #917: the levels counted are those one monster could take alone with all the Souls and gold of today. No "Les autres" header when everyone shown is ready, none at all when nobody shown is. Under headers both sections keep three columns, so a short row is left aligned. With a "!", the arrow sits to its left.
