# Combat effects

| Decision | Source |
| --- | --- |
| A hit flashes the monster white, a KO dissolves it in 2 px blocks over 0.6 s (scaled by replay speed); attack and ultimate keep their colour glow. | #40 |
| Monsters whose lineage synergy is active on their side pulse yellow together from the start of the fight; hidden links do not pulse. | #40 |
| The Hollow palette darkens the Mist enemies of the Hollow lineage (corrupted versions, GDD §4); Echo and Titan bosses and collectible monsters keep their colours. | #40; #169 |
| Photosensitivity, whole game: no full-screen or large bright flash, no saturated red flash, at most 3 flashes per second anywhere on screen (WCAG 2.3.1); "reduce motion" turns shake and flashes off. | Human, #291 |
| Echo / Titan boss: sprite x3, no HP bar of its own (energy and shield stay under it); the empty enemy cells shrink around it. The boss bar names the Titan affix in its colour (no affix icons yet). | #679 |
| The score counting up at the end is the result screen's score tile; on time up the boss only staggers. | #679 |
| #760: the strips of `docs/art/fight_fx` centred on the monster at 2x (3x on a boss), the block flipped on an enemy; HP popup shows the loss alone, the absorbed amount sits beside it with the shield icon; block and break replay the shield sound at 0.75 and 1.4; a fully absorbed hit has no flinch, impact or hit sound. The blue tint and swell of the gain stay. | #760 |
| An ultimate or blocked-hit sound waits so that its peak (`AudioCues.PEAKS`, measured in #781) falls on the impact; light and mist start at once. Block and break play at full level. | #777 |
