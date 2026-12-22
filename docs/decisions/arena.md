# Arena

| Decision | Source |
| --- | --- |
| Arena rewards (human, 2026-12-11): leaving or never sending a started fight is a loss; Éclats de Brume per fight: win 2, loss 0; season reward by final grade: Bronze 20, Argent 40, Or 70, Platine 100, Diamant 140, Mythique 200. | #556 |
| Arena server (E6-40): a season is closed for everybody at once by the first arena call of the next month; only a player who fought that season is ranked and gets a grade, a title and a reward, but every rating drops one grade. The defender's rating change applies at the start with the provisional loss, and is replaced with it. With too few players, the last three opponents come back. Offers are limited to 90 per 10 minutes. Suspicious wins (levels above the maximum, defender far stronger) are only flagged. | #557 |
| Arena core (E6-41): rewards are the server's answer (2 Éclats a win, 0 a loss) and `arena_grades.csv` per season; no gold, Souls or Mist Thread per fight (no amount decided by a human); a 404 from the server reads as "not open yet"; a fight counts for the daily quests. | #558 |
| Arena screens (E6-41): open from the start; first visit proposes the main team as defense, saved on "Valider ma défense"; the defense and gear are sent when the Arena or the Events open; offers kept 15 minutes, "Changer d'adversaires" once a game day; a started fight is sent before its replay; top 10 gives the title `arena_champion`; grade on the card and leaderboard only (profile and public popup later). | #558 |
| Arena grade (#839): profile shows this season (from `arena_me`) and the last paid season; the public popup reads `rating` from the `arena_public` view for the current Paris month, so a player who has not fought this month shows none. | #839 |
