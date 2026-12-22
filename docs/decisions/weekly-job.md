# Weekly job

| Decision | Source |
| --- | --- |
| The Titan and affix rotation need no server job: the game derives them from the week of the server time. | #53 |
| The game sends the Storyteller Rank to `players` at launch and resume; the reference rank is the rounded median of the players seen in the last 14 days (`config`), kept while there is none. | #53 |
| The cap is start + step x Monday resets since the `config` `launch_date` (set by hand at launch), at most 60; without that date it does not move. | #53 |
| Monday 03:15 UTC runs the maintenance, Thursday only reads the server (keeps the Free project active); Echo scores older than 30 days are deleted. | #53 |