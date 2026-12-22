# Team screen redesign

| Decision | Source |
| --- | --- |
| Two taps on the Team grid move a monster or swap two; orders stay with the monster. A tap on a card still adds or removes it (replaces nothing of #70). | #217 |
| Cards sort by level (default), power, element or role, and filter by one element or role; the choice is not saved. | #217 |
| A tap on a card opens its panel (replaces the add or remove on tap of #70 and #217). A card drags after a 0.25 s hold (a quicker swipe scrolls); a newcomer dropped on a taken cell replaces its monster; a monster dragged to the cards is benched. "!" = a level, a star or a new talent can be paid (relics left out). Synergies: elements, what they beat, lineages with an active bonus, active links. | #255 |
| The dragged monster (2x sprite, 80 % opaque, shadow) sits wholly above the finger, its bottom 16 px over the touch point; the drop goes to the cell under the finger, framed in gold meanwhile. | #339 |