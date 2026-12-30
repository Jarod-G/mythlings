# Sprites

| Decision | Source |
| --- | --- |
| E8-4 ships the 8 PixelLab `idle` strips, E8-6 the 29 others (human call: PixelLab): every monster and enemy has one. | Reviewer, #41; #169 |
| Colors map to Endesga 32 by OKLab distance; Mist and Light colors are kept for their elements (white becomes the lightest grey, light greys squeezed under it). | #41 |
| A sprite carries its element icon in the bottom left corner in combat and placement; the sheet shows the element badge; the large portraits of the sheet and monster screen are at 2x. | #41 |
| Redrawn sprites (28/12): `amarok_wolf` and `reef_hippocamp`, generated with ElevenLabs by the human's choice, one take each, then reduced to 48x48 in the palette and retouched. The wolf may keep white. Agents still never generate monsters. | Jarod |
| Every monster comes from a real myth or belief of a people of the world (Amarok: Inuit, hippocampus: Greek); a redraw keeps the traits of the myth. | Jarod, 28/12 |

- Awakened form (#889): baked into the frames (no shader, no cost in fight); flames clip at the top of the 48 px frame for the tallest monsters.
- With the switch off, a 5-star monster keeps the faint ring of 3 and 4 stars.
| The 15 item icons and the 8 story poses of the Storyteller come from two ElevenLabs sheets (one image each), reduced to 32x32 with the three key colours and to 48x48 in the palette, eyes retouched. The front view stays the one of the Conteur tab, Home and the map. | Jarod, 29/12 |
| Living background (#900): drawn by code, seeded particles, far bolt every 3.7 s; the awakening show closes onto it (no change to the show). | #900 |
| Interface icons redrawn from two ElevenLabs sheets of 28 (navigation, modes, stats, skills, stars, currencies, roles, statuses), one take each, cut to 24 and 16 px in the palette. Ids added: `star_off`, `star_awakened`, `plus`, `mode_race`, `atelier_*`. Fragments keep their old picture (the new one read as a brain). | Jarod, 29/12 |
| `storm_hare` redrawn (29/12): one simple ElevenLabs take in the style of the fox, kodama and nixie (front view, 35 rows, few colours); a first, more detailed take was refused. New redraws follow this simple look. | Jarod, 29/12 |
| Conteur outfits and animations: two ElevenLabs sheets validated by Jarod. `night` is animated from its own drawings; the seven others move by code-made frames from two drawings (breath, blink, jump). `star_reader`, `sea_wanderer` and `scribe` add purples and teals outside Endesga 32, which has none. | Jarod, 30/12 |
| #1017: the worn outfit replaces the base picture everywhere (another player's popup shows `night`, outfits are not shared). Camp: by the fire on the night hour (writes), by the house otherwise (idle), walks between the two when the hour changes; the map walks too. Story: talks while a box is written; drawn poses (think, surprised…) only in `night`, others keep idle; `happy` is joy. Result: in the middle of the team, joy on victory, idle on defeat. Veille: still picture. | #1017 |
| Region maps and relics: ElevenLabs pictures validated by Jarod, same path and level points as before (`LevelPath.POINTS` unchanged). Maps keep 64 colours of their own. Relics are 48 x 48; `assets/sprites/relics/` also holds the forged medallions, pedestal, bell jar, shelf, pouch, crystal, bat and seal for the screens to come. | Jarod, 30/12 |
