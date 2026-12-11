# New-player playtest (E12-8)

Human checklist. The scripted side is `tests/scenes/tutorial/test_new_player_walk.gd` (every step of
`data/tutorials.csv` shows); this checks that a person understands it.

**Setup**: install the APK on a phone with no save (or clear the app data). Give it to someone who
never saw the game. Do not explain anything; note where they hesitate for more than a few seconds.

## First session (about 5 minutes)

- [ ] The opening and the Storyteller's welcome read at their pace; skipping works.
- [ ] The hand leads to Jouer, the level, Combattre and the fight without a wrong tap.
- [ ] They can say why they won, and what they gained.
- [ ] After the fight they find the team tab and understand front and back.

## First hour

- [ ] The "!" on the Grimoire leads to a first level-up; holding the button is understood.
- [ ] The chest on Home is found and understood (gains while away).
- [ ] A finished quest is claimed.
- [ ] A missed capture: the Fil du Destin bar makes sense.
- [ ] Element advantage is understood well enough to change a team after a defeat.
- [ ] They know where each currency comes from (tap the pill, the "+").

## Later modes (when they open)

- [ ] Puits, Écho, Titan, leaderboard: the one-line lesson is enough to try.
- [ ] Awakening and relics: they find the screen again without help.

## Always

- [ ] Android back never traps or closes the app by surprise.
- [ ] No text cut, overlapping or too small.
- [ ] Ask at the end: what is the goal of the game? what would you do next?

**Findings**: one GitHub issue per problem, label `type:bug` and `agent:quentin` (screens) or
`agent:jarod` (rules, numbers), with the screen and what the player expected.
