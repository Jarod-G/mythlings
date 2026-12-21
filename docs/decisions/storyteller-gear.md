# Storyteller gear UI

| Decision | Source |
| --- | --- |
| `ItemIcon` (`ui/components/item_icon.gd`, 40 px, rarity frame, "+N" badge): art `icons/<model>.png` (#697), else the worn layer cropped to its pixels, else the slot glyph. Atelier cards and reveal popup, Conteur slot sheet rows use it; other lists follow in later PRs. | #696 |
| Atelier cost lines are `CostLabel`s (`{cloth} 12 / 18`): the currency icon replaces the name. | #696 |
