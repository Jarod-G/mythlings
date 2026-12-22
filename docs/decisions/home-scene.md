# Home scene

| Decision | Source |
| --- | --- |
| Home currency pills have no "+": the tap on the pill opens its tooltip with "Où en gagner" (human, #579). | #579 |
| The backdrop and the wild monsters are drawn in code (placeholders until the assets); each attack pops "Attaque"; one forest for every region for now. | #243 |
| The chest is a pixel chest drawn in code: closed and still with nothing due; open, glowing, wiggling, with a "!" and the gold on a pill for any gain ("0" if only XP or essences). Counted again every 20 s; a tap opens the expedition panel or says there is nothing; it bounces when coins land. | #243, #271 |
| Home is capped at 30 fps and the loop stops off Home or in the background; `set_reduce_motion` freezes it, the setting itself comes with #242. | #243 |- Petting (#711): sound is `ui_toggle` (Kenney, CC0) at pitch 1.5, vibration 20 ms; 48 px touch square; a tap during a reaction queues one; with "Réduire les animations" the hearts stay still and fade, no hop or nod.
| Home is capped at 30 fps and the loop stops off Home or in the background; `set_reduce_motion` freezes it, the setting itself comes with #242. | #243 |- Home polish (#712): approved art kept as JSON in `tools/icons/home_art.json`, drawn by `build_icons.gd`; wild monsters at x1, slime on the path, wisp and bat flying; a hit squashes them.
| Home is capped at 30 fps and the loop stops off Home or in the background; `set_reduce_motion` freezes it, the setting itself comes with #242. | #243 |- Eight icons (#715): approved 24 px art in `tools/icons/icon_art.json`; 16 px versions redrawn there by hand.
