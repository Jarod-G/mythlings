# Balance audit

| Decision | Source |
| --- | --- |
| The audit player keeps the starter team and cells, plays campaign, sweeps, Echo, Titan, Well then replays, and collects expeditions 1 / 2 / 3 times a day for 5 / 20 / 45 minutes; one fixed seed; no Titan rank rewards. | #369 |
| Campaign enemy levels (#372): levels 1 to 7 keep their values (a new player always wins the first fights); from 8 on, enemy level = the level giving ~70 % (Guardians ~40 %) to the 45 min profile's team at its first try, smoothed (median of 5, never lower than the level before). Well floors keep their values (reference teams in `tests/fixtures/well/`); follow-up. | #372 |
| #737: the audit also tries every placement of the team on each Guardian (90 % or 10 % of winning placements = "does not matter"); the audit measures, a later story changes data. | #737 |
| #827: all 6 audit changes applied. `forges_20` +2 instead of +4 (+4 walled the 45 min team). `forest_10`/`forest_20` enemy teams changed. `forest_02` 32, `forest_07` 31, `forges_02` 43: lower `forges_02` pushes the pacing targets out, so it stays a short wall (3 days, was ~20). | #827 |
