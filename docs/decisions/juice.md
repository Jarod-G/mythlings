# Juice

| Decision | Source |
| --- | --- |
| "Réduire les animations" (settings, off by default, in `user://settings.cfg`) stops every move below, the Home idle battle, the combat shake and the hit flash. | #242, #291 |
| Buttons squash and bounce, panels over a dim background pop in, badges wiggle on appearing, owned portraits breathe and hop on a tap, "Jouer" and the next level or floor pulse, Home currencies tick up with flying icons, a capture card sparkles gold (no flash). The Home battle keeps its own idle moves. | #242 |
| Fight music: the region of the campaign level; `boss` for the Titan, the Echo and the Guardian levels; the former `combat` track elsewhere (Well, challenges). New tracks sit at the menu track's loudness. | #738 |
| Cries: one per lineage, pitch 0.85 to 1.35 from the monster id, a cry asked for while one is heard is dropped. No cry during a fight, only where one monster is looked at (capture reveal, petting, sheet) (#759). They replace the capture squeak and the petting click (the Conteur keeps the click). | #738 |
| Cries: one per lineage, pitch 0.85 to 1.35 from the monster id, a cry asked for while one is heard is dropped. They replace the capture squeak and the petting click (the Conteur keeps the click). | #738 |
| Fight sounds: crit +3 dB, heal and shield -8 dB; a sound asked again restarts its own voice. Coins and Storyteller level-up are heard on any gain (`main.gd`), except on the fight screen (the result list tells them) and the race (at the arrival). | #742 |
