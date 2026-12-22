# Score upload

| Decision | Source |
| --- | --- |
| `game_version` is `application/config/version` of `project.godot`, 0.1.0. | #207 |
| Waiting scores are tried again every 30 s (backoff permitting), which covers the network coming back; launch, resume and a new score skip the backoff. | #207 |
| "Mettez le jeu à jour pour envoyer vos scores." shows on Home until another tab is opened. | #207 |