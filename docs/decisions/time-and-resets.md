# Time and resets

| Decision | Source |
| --- | --- |
| Daily reset 04:00 Europe/Paris; weekly reset Monday 04:00 Europe/Paris (time zone + local hour, DST-aware). | Human, #6 |
| A "day" in the game is the game day starting at 04:00 Europe/Paris, not the calendar date. | Review of C3, #69 |
| Weeks since launch are counted at the weekly reset, from the launch date in the server config; the core takes the count as input. | #86 |