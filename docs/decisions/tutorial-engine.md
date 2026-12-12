# Tutorial engine

| Decision | Source |
| --- | --- |
| A tutorial is a chain of `tutorials.csv` rows named after its first step; a trigger is "<screen>" or "<screen>:<fact>". | #325 |
| A step with a target advances by playing and offers "Passer"; one without offers "Suivant" and "Passer"; a single line only "Compris". | #325 |
| A last step pointing at a tab ("nav_<screen>") ends when that screen shows. | #325 |
| Lines already read show again until a step without target (the fight) is reached; a chain never jumps over such a step. | #325 |
| The Book lists "Revoir les tutoriels"; replaying one resets it and opens its tab when the player has it. | #325 |