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
