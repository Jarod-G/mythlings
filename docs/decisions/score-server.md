# Score server

| Decision | Source |
| --- | --- |
| V1 plausibility: team power within per-level bounds, damage at most 60 times the power, Well floor and attempts within the game's maximum; wide limits in the `config` table. | #50 |
| Rate limit: 30 submissions per 10 minutes and player; refused ones count, a repeat of an accepted id does not. | #50 |
| The top 100 teams show once the reset and the 10 minute grace delay are past, so that no late score can copy them. | #50 |
| A better score is a higher score, then lower power, then fewer attempts; otherwise the first one stays. | #50 |
| Monster usage (E9-5): views over the stored scores, no new data collected; a monster counts once per team; the alert looks at the last closed Balanced week and warns in the weekly job; readable by `service_role` only. | #54 |
