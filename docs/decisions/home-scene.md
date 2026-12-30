# Home scene

| Decision | Source |
| --- | --- |
| Home currency pills have no "+": the tap on the pill opens its tooltip with "Où en gagner" (human, #579). | #579 |
| The backdrop and the wild monsters are drawn in code (placeholders until the assets); each attack pops "Attaque"; one forest for every region for now. | #243 |
| The chest is a pixel chest drawn in code: closed and still with nothing due; open, glowing, wiggling, with a "!" and the gold on a pill for any gain ("0" if only XP or essences). Counted again every 20 s; a tap opens the expedition panel or says there is nothing; it bounces when coins land. | #243, #271 |
| Home is capped at 30 fps and the loop stops off Home or in the background; `set_reduce_motion` freezes it, the setting itself comes with #242. | #243 |- Petting (#711): sound is `ui_toggle` (Kenney, CC0) at pitch 1.5, vibration 20 ms; 48 px touch square; a tap during a reaction queues one; with "Réduire les animations" the hearts stay still and fade, no hop or nod.
| Home is capped at 30 fps and the loop stops off Home or in the background; `set_reduce_motion` freezes it, the setting itself comes with #242. | #243 |- Home polish (#712): approved art kept as JSON in `tools/icons/home_art.json`, drawn by `build_icons.gd`; wild monsters at x1, slime on the path, wisp and bat flying; a hit squashes them.
| Home is capped at 30 fps and the loop stops off Home or in the background; `set_reduce_motion` freezes it, the setting itself comes with #242. | #243 |- Eight icons (#715): approved 24 px art in `tools/icons/icon_art.json`; 16 px versions redrawn there by hand.
| Home is the druid's camp (#857): no idle battle, path or region colours any more; the gold pops from the chest while there is something to collect. | #857 |
| The picture is 2x at the top of the screen; a taller phone puts 60 % of the extra height above it (flat sky colour) and the rest below (grass). | #857 |
| "Jouer" names only the level ("Niveau 9"), like the mockup; region and stars stay on the map. | #857 |
| The house sentence stands over the fire for 6 s; a stage is marked seen on Home (`home_camp`) apart from the profile. The first stage says nothing. | #857 |
| `camp.png` stays for the Book's chapter pictures; `camp_cabin` and `camp_tower` are gone. | #857 |
| Ready arrows (#907): an arrow that would cover a tag, « Jouer » or a face is skipped for the next monster; all hide while one is petted or a tutorial line shows; a ready monster waits half as long between hops. | #907 |
| Guardian trophies: drawn over the house under the winter decor; the card has a « Fermer » button; no drop with reduce motion. | #870 |
| Camp hours (#869, `camp_hours.csv`): the phone's clock is read every 10 s and on return to Home or to the app; the cross-fade runs only while the backdrop animates, else the change is plain. The profile pictures follow the hour too, without fade. | #869 |
| Clouds and mist are drawn in code over the art; flames, sparks and lantern glow stay at every hour; the winter dressing is the same at every hour. Tags and pills are opaque, so their contrast does not depend on the hour. | #869 |
| Goal plate (#915): "the Titan open and not beaten" is the region Titan, not the weekly one. A Titan tap opens the map on its region, a Thread the monster sheet, the house the profile. | #915 |
| Visitor (#872): the shape stands left of the house; the visit of the day is kept in `settings.cfg`, so a catch never brings a second one that day; a monster of two open regions is told for the first. | #872 |
| The thanks stay 4 s, the first time Home shows after the catch on the same day. | #872 |
| Layout B (#965): a short screen cuts the sky so the team stays over "Jouer"; a wide one centres the picture and stretches its outer columns. | #965 |
| A new trophy shows as a dot on the house and drops on the shelf when first opened. Without a trophy the house is not tappable. | #965 |
| Santa hats are gone (`season_hats.csv` removed); the season stays in the decor. | #965 |
| Night sleep (#955): "night" is the camp hour; the watcher changes at noon, so it holds the whole night; a monster alone sleeps; woken for 4 s; sleepers do not hop. | #955 |
| The camp is redrawn from ElevenLabs sheets (ground, objects, giant): the house is a **sleeping stone giant** that grows with the rank, 10 drawings over the 21 stages with small additions between them (flowers, mushrooms, butterflies, lights). Three other ideas (hut on bird legs, caravan, book house) were not kept. | Jarod, 29/12 |
| The fire is apart from the ground (`camp_fire.png`: three flames, embers) and is alive on Home and in the story. Morning, evening and night are made from the day picture. | reviewer-jarod, 29/12 |
| The visitor stands before the giant, between the board and the fire. In the story the giant's door opens on the dark when someone looks out. | reviewer-jarod, 29/12 |
| Christmas theme off: no row in `seasons.csv`. The scene code stays; to bring it back, add `christmas,12-01,01-01`. | Jarod, 30/12 |
| Monsters ready to level up wear a small winged star instead of the green arrow. | Jarod, 30/12 |
