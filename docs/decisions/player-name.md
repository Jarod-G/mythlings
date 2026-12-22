# Player name

| Decision | Source |
| --- | --- |
| The default `Conteur-<4 digits>` is drawn on the phone and sent like a chosen name; the server draws one for rows created without a name. | #211 |
| Allowed letters: Latin ones with French and western accents; blocked words are searched without case, accents, spaces, `-` or `_`; the short list avoids words found inside normal ones. | #211 |
| The name screen is offered on the first return to Home or the map after the first campaign win, never at launch; a name the server refuses goes back to the previous one. | #211 |
| Profile: avatars 0 to 3 are Ember Fox, Granite Ram, Reef Hippocamp and Moss Toad (0 by default), whether owned or not; from E10-35 every other monster follows in `monsters.csv` order (index = position after the four, the file only grows at its end), chosen only once owned, a locked one shows as a silhouette and a tap says "Capturez <name>"; `players.avatar` now accepts 0 to 255 (migration 20261203000000, additive, no contract change). The team snapshot is taken when the profile opens and is 24 h old (`balance.csv`), and keeps monster ids and power; an empty team keeps the last one. The name moved from the settings to the profile. | #274 |