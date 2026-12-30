# Storyteller gear UI

| Decision | Source |
| --- | --- |
| `ItemIcon` (`ui/components/item_icon.gd`, 40 px, rarity frame, "+N" badge): art `icons/<model>.png` (#697), else the worn layer cropped to its pixels, else the slot glyph. Atelier cards and reveal popup, Conteur slot sheet rows use it; other lists follow in later PRs. | #696 |
| Atelier cost lines are `CostLabel`s (`{cloth} 12 / 18`): the currency icon replaces the name. | #696 |
| Public profile: half-size islet centred above the team; a tap swaps it for the worn list (no "+N" badge on the 30 px icons). Profile also sent when leaving the Conteur tab. | #629 |
| Items are never drawn on the Conteur (human, 2026-12-22): no `<slot>_<model>.png` layers; tiles and lists use `icons/<model>.png`. Base looks and rarity aura stay. | #697 |
| #701: the collection is a header button, not a fifth tab; the slot filter keeps "Tous" (default) and scrolls; every item tab picks a row and acts with one bottom button, which leads to the missing material when the recipe is short; "Fusionner tout" stays on top of its tab; the reason sits above the button. | #701 |
| Collection showcase (#776): back returns to the Atelier; the material chips and tabs hide, the slot filter stays; a silhouette tells craft or fusion. | #776 |
| Conteur island (#714): sky behind the title and island, island tip under the gear row, popup island at 2x without the sky; the tab team button is gone (Home keeps it). | #714 |
| #991: main stat and own effect belong to the model (`storyteller_gear.csv`, column `common`); stat scales in `gear_stats.csv` (`gear_slots.csv` removed). The C1 v6 shape is unchanged: two items with one main stat are summed. | #991 |
| #991 screens: `GearLines` words an item everywhere; "Porté / Nouveau" colours per stat; the collection cell is the item sheet (with the reveal popup and the slot sheet rows); the "Vos effets" card replaces the stat chips and scrolls. | #991 |
| #991 numbers: team power counts each main stat and own effect by `balance.csv` `gear_power_*` (main stats measured in real fights, `tools/balance/gear_values.gd`); regeneration is half and boss damage double the common numbers; Attack and Speed main stats are scaled 0.5. | #991 |
| #1000 Atelier on a workbench (mockup approved by Jarod): tools and slots replace the tabs and "Tous" (the collection keeps its filter). Craft and forge act at once; fusion and recycle ask only above Common, "Fusionner tout" (beside the button) when it would spend such an item. Team power stays in that popup only. The chosen tool is framed, not honey (#932). Under 620 px the parchment drops the name and "Idéal pour" and the bench front runs under the tools. | #1000 |
| Outfits (#1015), prices in gold against ~2250 gold a day for a 5-minute player: skald 3000, scribe 5000, fox_keeper 8000, druid 12000, star_reader 18000, marigold 26000, sea_wanderer 40000 (112000 in all, about 50 days of every gold). | #1015 |
| Outfits are apart from the gear looks (`storyteller.appearance`), untouched. State in top-level `outfits` (C3 v26); a cloud conflict keeps both saves' outfits. The v25 save field `duo_paid` (#944) was migrated here; its rules stay in #944. | #1015 |
| Outfit texts name the garment and never gender the wearer: the Conteur is the player. | Jarod, #1016 |
| Atelier (#1019): one height a screen size; the parchment keeps a fixed height (unseen when empty), the wall goes up to the top. A short screen shows no sliver of the next cards, and card art shrinks to its box. | #1019 |
| An item name takes the light colour of its rarity's picture ramp (`GearLines.name_color`) everywhere. | #1019 |
| The craft and forge show: two blows of a real hammer (ElevenLabs strips supplied by Jarod), sparks, then a light behind the item. | Jarod, 30/12 |
