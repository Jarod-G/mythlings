# Fight screen

| Decision | Source |
| --- | --- |
| Pause shows while the replay runs; "Quitter" goes where back went (placement, or the Well after a cleared floor). Only the Echo and Titan ask again, saying the attempt stays counted (gains are applied when the fight starts). Restart plays the same log from 0:00 at x1. Music goes on. | #337 |
| Scenery drawn in code per place (the two regions, Well, Echo tinted by the boss element, Titan; forest otherwise), saturation and brightness capped. | #291 |
| The scenery is a ground seen at 3/4 from above, no horizon or sky: sand, shallows, flagstones with runes and side mist, light vignette, soft shadow under each unit. It stays still with "reduce motion". | Human, #301 |
| Each ground has its own props, on the sides and between the grids: ruins, skull and cactus (Dunes); sandbanks, coral and a wreck (Archipelago); well mouth, chains and candles (Well); floating crystals and a runic circle in the element color (Echo); broken pillars, ash cracks and a carved glyph (Titan). | Human, #301 |
| The clock shows the elapsed fight time. The boss bar shows for the single enemy of the Echo and the Titan; notches and "Phase n / 3" for the Titan only. | #291 |
| Statuses are 16 px icons (name as tooltip), replacing the status text of #183. | #291 |
| Effects: a trail on basic attacks and an impact in the attacker's element (the target's own without an attacker), a charge with a darkened ring (one at a time) around an ultimate's caster, whose swell stands for the zoom, a KO burst. At most 24 alive. | #299 |
| A 3 px, 0.2 s sideways shake of the two grids on a KO or a hit of at least 20 % of the target's max HP. | #299 |
| Flashes: the whole replay starts at most 3 in any second (changes within 20 ms count as one); beyond that a hit only shakes and attack, ultimate, heal and shield keep their move without brightening. The hit flash peaks at 65 % white. | #299 |
| "Réduire les animations" also removes the particles, trails and darkening, and every brightening of a unit. | #299 |
| Monsters are drawn at 2x (bosses 3x) with 8 empty rows of the frame left out above them; the element icon sits on the plate left of the bars (76 px + icon = 92 px) instead of over the sprite; lunge, recoil and heal hop grew with it. | #721 |
| The air of a ground is drawn by `FightBackdrop.particles` (24 at most, in place of the old motes), stops under the veille screen (group `VeilleScreen.DIMMED_GROUP`); Titan and Echo keep their mist only, the Well its motes. | #751 |
| Campaign grounds are pictures (#810): 2x, centred, mirrored below on taller screens, no vignette, not darkened (readability checked on the palest and darkest monsters). Other places keep the drawn grounds; the forest drawing stays as the fallback. | #810 |
| Top line (#858): speed, "Vous" life, time, "Ennemis" life, "Passer" (when allowed, one tap) and pause; buttons 48 x 46, no panel. A boss hides the enemy total and keeps its own bar. | #858 |
| "Auto" badge (#1013): its own row under the speed button (the fight tightens its margins to stay inside 640 px), only on campaign fights. Off then on again in the same fight takes the run back with its count; on in a fight that ends the run (defeat, new monster) says so on the result. The one-time line shows beside the badge until it is tapped; its mark is a device setting (`user://auto_badge.cfg`). | #1013 |
| Fight grounds of the four regions: pictures supplied by Jarod, Dunes and Archipel darkened so that the monsters stand out. | Jarod, 31/12 |
