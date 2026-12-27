# UI kit

| Decision | Source |
| --- | --- |
| Dark fantasy kawaii (`docs/UI.md`): flat rounded boxes replace the Kenney 9-slices (files kept), candle-gold frames; icons are original 12 x 12 masks written at 16 and 24 px; element icons are redrawn by #231. Body font: see #214. | #213 |
| Wood kit (#848): the 2x pictures are built by a tool; chips and badges stay flat (too small for the nine-slice). Confirm is the secondary wood tinted green, a ghost button the tab wood. Main button labels are Alagard 16 (both lines on Home). | #848 |
| #849 blocks are theme variations, never a box built by a screen: `Card` (6 px inside the rim), `TightCard`/`SlimCard` where height or width is counted, `HighlightCard`, `Strip`, `Plate`/`AmberPlate`, `Backdrop`/`PageBackdrop`, `Parchment*`, `Stone*`, `AmberBar`. Still flat, on purpose: chips, badges and pills (too small for the nine-slice), page dots, bar fills with their own colour (stats), focus and selection outlines, rarity and element frames (item, gear, monster card), round tinted buttons (element filters, region chests), tints and shadows over art, fight HUD labels, the hold fill. | #849 |
| #849 story scenes, the letter and the book are parchment; Lost Echoes, regions in the Mist and the Titan's name are stone; the merchant's, fishing and garden bubbles are wood cards. | #849 |
| #849 an element or region colour shows as a thin band on the card, not as a coloured border. Home: "Jouer" in Alagard, the next level under it in Nunito (full region name now fits). | #849 |
| Light buttons (#931): tabs are frameless, `tab_selected` when current; `GhostButton` shows that plate while pressed. | #931 |
| Light buttons (#931): `ConfirmButton` is the dark plate tinted green; the switch knob is the wood label when off. | #931 |
| Light buttons (#931): `CardButton` keeps the card art, with its own 8 px edge offsets. | #931 |
