# Home and navigation

| Decision | Source |
| --- | --- |
| Home has no mode cards: top bar (name, rank, XP, gold, scales, Mist Shards), quests and settings side buttons (the book waits for #224), the idle scene, the chest and "Jouer"; modes are in the navigation bar (replaces the six cards of #36). | Human, #216 |
| Réglages sits on the right edge under the top bar, Quêtes (later the book) on the left; the profile button of #274 goes above Réglages. | #273 |
| A locked tab or quests button tells its condition with the progress ("Rang de Conteur 3 : 2/3"). | #216 |
| Tabs without a screen yet show a "Bientôt" placeholder; Android back returns from them to Home. | #36 |
| The sound, music and vibration switches sit behind a "Réglages" button on Home. | #36 |
| Unlock thresholds are in `mode_unlocks.csv` (`UnlockRules`); an unlisted mode stays locked. Completed chapters are not stored on their own: `Campaign.chapters_done` derives them from the level stars of C3 v2. | #122; #27 |
| Patch notes are `Name · sentence.`, 120 characters at most; the letter shows the name in bold, text 15 px, bullets, a count per section; all older notes were rewritten that way. | #677 |
| Settings (#775): group "Affichage" becomes "Jeu"; reminders keep their own card; news, prologue, credits and version sit at the bottom; sign out keeps no confirmation (nothing is lost). | #775 |
| #938: the bottom bar uses the 24 px icons drawn at 2x (48 px; 64 px was too heavy next to "Jouer"), no label or frame change; they may stand a few pixels above the bar. The defeat and victory teams close up when the outermost monster would pass the screen edge. | #938 |
