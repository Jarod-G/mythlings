# Catch-up shop

| Decision | Source |
| --- | --- |
| Scales buy packs (`shop.csv`): 10 fragments of an owned monster for 40, 40 essences of an element for 30, 2 000 gold for 25, 500 Souls for 30; each at most 5 times per ISO week (Monday 04:00 Paris, as the Titan). Values proposed, tunable in data: about a quarter more income than a 45 min player earns, a Scale income of about 250 a week. | #391 | XP pack replaced by a Souls pack at 30 Scales (human, #422).
| C3 version 7 adds `shop` (week and packs bought that week); a version 6 save migrates with it empty. A purchase is one change: price, goods, count. | #391 |
| The shop opens from its Marché card (not from Home); a pack is bought by a long press, the monster or element is chosen on the card. | #391 |
| #764 replaces the picker, confirmation and reward pop of both shops with one `PurchaseSheet`; the first target and one pack are picked at opening; a fragments target shows the next awakening need; "»" stands for the arrow (no glyph in the font); the shop title is smaller (20) to hold on one line beside the "?". | #764 |
