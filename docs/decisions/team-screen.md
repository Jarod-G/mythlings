# Team screen

| Decision | Source |
| --- | --- |
| A tap adds a monster to the team or sends it to the bench, saved at once; there is no confirm button. | #70 |
| A newcomer takes the first free cell (front row first, left to right); monsters that stay keep their cell and orders. A sixth pick is refused with a message. | #70 |
| Monsters are listed by level (highest first), then id, so rows do not move on a tap. | #70 |
| Each monster has a short `monster.<id>.description` and a Grimoire entry `monster.<id>.grimoire` in `strings.csv` (not a separate CSV: it is the only file for French text). | #42 |
| Saved teams (C3 v15): as for mode teams, units no longer owned are left out on load and an emptied slot is freed. | #747 |
