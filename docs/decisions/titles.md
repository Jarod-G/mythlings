# Titles

| Decision | Source |
| --- | --- |
| Titles come from goals the core checks (days played, levels cleared, monsters captured, rank, Well floor, a max awakening, a unique relic, Titan top 100); nine to start, names and goals in `titles.csv` / `strings.csv`. Arena titles come with #558. | #559 |
| Unlock checks run each time Home is refreshed (back from a fight, a purchase), with a "Nouveau titre" message; one title worn at most, under the name on the profile, the popup and leaderboard rows. | #559 |
| The leaderboard view gets `title_id` (from `public_profile`) in a new migration; a client without it shows no title. Needs `db push`. | #559 |