# Hand-fired ultimates (trial)

| Decision | Source |
| --- | --- |
| Trial in one place: Réglages > "Essai : je lance les ultimes". The team against its current level, no reward, no save change, x1 only. Every other fight is unchanged. | Jarod, 30/12 |
| A full gauge waits for a tap. The fight is simulated again with the taps so far (`CombatEngine.by_hand`, `casts`): the past stays the same, so seed + taps = same fight. | trial |
| Ultimates close in time make a chain; each monster counts once; a lone one is weaker than usual. Flame then storm = blast. Values: `trial_*` in `balance.csv`. | trial |
| Energy gained with a full gauge is kept for the next one (one gauge at most), so waiting costs nothing. | trial |
| Shown as one card per monster between the teams, slow time while a chain can go on, "Combo ×N" and the damage at its end, a guide of three steps the first time. A monster already in the chain cannot be tapped until the chain ends. | Jarod, 31/12 ("je comprends rien") |
| Kept or removed whole once Jarod has played it. | Jarod, 30/12 |
