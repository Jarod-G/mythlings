# Placement

| Decision | Source |
| --- | --- |
| The orders panel shows above the grid for the selected monster; a tap on an order keeps the monster selected. | #18 |
| Order details show on a 0.4 s press, which does not change the order; their thresholds are read from `balance.csv`. | #18 |
| Orders are not part of the placement undo history, and stay on a monster sent back to the bench. | #18 |
| Saved teams (mockups #792): a "Mes équipes" card at the top of the placement with the standard and name of the team on the grid, power beside it; the list is full screen, a tap loads, "..." replaces, renames or frees. Hidden for the imposed challenge team. "En place" ignores orders; names at 24 px, 16 when too wide; no icons in the options sheet. | #748 |
| Emptying a slot asks too; a replaced slot keeps its name, a new one is "Équipe n". The current grid can be saved with fewer than 5. | #748 |
| Team names stay on the phone: the cloud copy carries the slot number instead (`CloudSave.without_team_names`), shown as "Équipe n" if restored. | #748 |
