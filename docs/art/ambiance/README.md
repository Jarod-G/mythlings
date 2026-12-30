# Ambiance art (approved by Jarod, 2026-12-22)

Source pictures for the stories of the Design canvas "Mythlings — ambiance et lisibilité"
(https://claude.ai/artifact/HgViouqWgM3YQKBdjeBd6i). Not loaded by the game: each story copies what it needs into
`assets/`. Use the files as they are, nearest filter, whole scale only.

| File | Size | Scale | Use |
| --- | --- | --- | --- |
| `pond.png` | 180x320 | 2x | La Pêche, full screen |
| `garden_bg.png` | 180x320 | 2x | Le Jardin, five empty beds at (8,128) (64,128) (120,128) (8,206) (66,206), 51x35 each |
| `plant_<seed>_<1..3>.png` | 54x52 | 2x | sprout, growing, ripe; drawn at the bed's place minus (2,14) |
| `plot_brambles.png` | 54x52 | 2x | locked bed, same place |
| `library` `forge` `market` `gate` | 180x120 | 2x | top banner of Grimoire, Atelier, Marché, Événements; they fade into `1c1714` |
| `camp` `board` `desk` `tune` | 180x120 | 2x | top banner of Profil, Quêtes du jour, Livre du Conteur, Réglages; same fade |
| `camp_cabin` `camp_tower` | 180x120 | 2x | Profil banner at a higher Storyteller Rank; same scene as `camp`, only the shelter changes |
| `war` | 180x120 | 2x | top banner of Mes équipes |
| `pennants` | 72x32 | 2x | one 24x32 standard per saved team: red, blue, green |
| `win` `lose` | 180x120 | 2x | the hill behind the team at the end of a fight, 18 px from the top |
| `el_<element>` (8) | 180x120 | 2x | landscape behind the monster on its sheet, by element |
| `map_dunes` `map_isles` `map_forest` `map_forges` `map_peaks` `map_tundra` | 180x320 | 2x | campaign map, ten levels a picture (the region uses it twice). Path points, in picture pixels, first level first: (92,286) (136,262) (104,236) (52,220) (44,186) (88,166) (134,150) (128,114) (82,98) (90,56) |
| `fog` | 180x320 | 2x | the Mist over a region not reached yet; opaque |
| `ground_dunes` `ground_isles` `ground_forest` `ground_forges` `ground_peaks` `ground_tundra` | 180x320 | 2x | fight ground of each region, already darkened, middle left clear |
| `colosseum` | 180x120 | 2x | top banner of the Arena |
| `grades` | 240x40 | 1x, 2x | six Arena emblems of 40x40: bronze, silver, gold, platinum, diamond, mythic |
| `home_camp_night` `_morning` `_day` `_evening` | 180x320 | 2x | Home at each hour, without the house. Objects to tap, in picture pixels: board (5,154)-(47,206), book (140,166)-(170,206), chest (16,236)-(42,256), mailbox (152,214)-(177,256), house (60,110)-(120,164); fire at (90,206) |
| `home_house_<hour>` | 1260x408, 7 x 3 frames of 180x136 | 2x | The sleeping stone giant (29/12), 21 stages in reading order (ranks 1, 5, 10 .. 100). Put the frame at (0,38) of the camp of the SAME hour: glows are already mixed with that sky |
| `home_trophies` | 4 frames of 24x34 | 2x | Phoenix feather, hydra fang, fox mask, serpent ring. Base centre (12,33) of the frame at (17,152) (138,152) (153,152) (168,152) of the camp, over the house |
| `mockups/home_*` `fight_light` | 360x640 | | Home by rank and hour, trophy, visitor; `home_house_stages`: all stages; fight with one HUD line |
| `mockups/place_link` `place_hint` `place_orders` | 360x640 | | Placement on the ground of the fight: active link, link to guess, orders |
| `mockups/home_absence` `home_decor` | 360x640 | | Card at the return; decorating the camp |
| `home_camp_<hour>_out` `home_house_<hour>_out` | as the pictures without suffix | 2x | The same camp with the fire out |
| `home_camp_night_low` `home_house_night_low` | same | 2x | The same camp, night, with a small fire (story scenes) |
| `story_book_torn` | 180x130 | 2x | The Grimoire open, first page torn |
| `story_embers` | 180x320 | 2x | A piece of page on embers; text area (28,116)-(150,184) |
| `mockups/story_*` | 360x640 | | Story scene, close-up with choices, last image of chapter 1, notebook |
| `mockups/awakened_forms.png` `.gif` | | | Awakened form (5 stars), one monster per element, before and after, still and moving. Drawn by the game from the usual sprite |
| `heart_full` `heart_half` `heart_empty` `.png` | 9x9 | 2x or 3x | Hearts of friendship, never the red heart of the HP |
| `mist_peaks` `mist_tundra` `.png` | 168x56 | 2x | Row of a region still in the Mist: its shadow, no name |
| `mockups/home_goal.png` `defeat_level_up.png` `grimoire_ready.png` | | | The goal of the moment on Home, level up and retry after a defeat, ready monsters first in the Grimoire |
| `mockups/home_ready_to_grow.png` | | | Home: an arrow over the monsters that can level up |
| `mockups/report_problem.png` | | | Report a problem, with the picture of the screen |
| `mockups/friendship_sheet.png` `friendship_card.png` `friendship_result.png` | | | Friendship: heart on the sheet, its card, a heart gained after a fight |
| `mockups/regions_guessed.png` | | | Region chooser with the shadows of the last two regions |
| `mockups/sheet_owned.png` | | | Souls and gold owned, on the monster sheet |
| `mockups/team_level.png` | | | Level the whole team at once |
| `mockups/light_home.png` `light_sheet.png` `light_team.png` | | | Light buttons: camp, monster sheet, level the team (sprites in `docs/art/ui_kit/light/`) |
| `mockups/home_b.png` | | | Home chosen by Jarod on 28/12, 360x770 (his phone); `home_camp_*` redrawn without chest and mail box |
| `mockups/sheet_no_scroll.png` | | | Monster sheet, Stats tab without scrolling |
| `mockups/fishing_levels.png` | | | Fishing with levels, rarities and collection; playable: `docs/art/prototypes/minigames.html` |
| `mockups/return_recap.png` | | | Return and expedition recap, approved by Jarod on 28/12; replaces `home_absence.png` |
| `mockups/mine_race.png` | | | Mine and race of the prototype, approved by Jarod on 28/12 |
| `mockups/map_titan.png` | | | The region Titan on the map and what beating it brings |
| `mockups/sheet_five_stars.png`, `living_backgrounds.png` `.gif` | | | Sheet at 5 stars: living background, one per element (16 frames of 110 ms) |
| `sky.png`, `island.png` | 120x150, 120x114 | 3x | Conteur tab; island at (0,36) in the sky, feet at (60,67) of the island |
| `race_<element>.png` | 180x320 | 2x | La Grande Course, one ground per course element; six lanes 21 px high from y=78, start line x=38, finish x=154 |
| `tower_sky.png` | 180x320 | 2x | Les Échos perdus, still background |
| `tower_floor.png`, `tower_top.png` | 180x44, 180x72 | 2x | one floor, repeated (balcony where the feet stand at y=36), and the summit with its chest |
| `*_24.png` | 24x24 | 1x | eight redrawn icons |
| `relic_<id>.png` | 32x32 | whole only | the six unique relics, by id of `unique_relics.csv` |
| `mockups/profile` `quests` `book` `book_page` `settings` `collection` | 360x640 | | the screen of the same name |
| `mockups/placement` `teams` `teams_options` | 360x640 | | saved teams: the entry on the placement, the list, the options sheet |
| `mockups/victory` `defeat` `monster_sheet` | 360x640 | | the screen of the same name |
| `mockups/map_*` `regions` `region_fog` `region_reveal` `duos` | 360x640 | | campaign map, choice of a region, a region in the Mist, its reveal, duos of the Grimoire |
| `mockups/fight_*` | 360x640 | | a fight in each region |
| `mockups/arena` `arena_opponents` `arena_ranking` | 360x640 | | the Arena |
| `mockups/shop_*.png` | 360x640 | | the shops of the Marché: Comptoir, purchase sheet, Reliques. The shop banner is `market.png` at 3x, cut on one stall |
| `AlagardFR.ttf` | | | Alagard plus 39 French glyphs (accents, ç, œ, ’, «», …) |

Alagard is by Hewett Tsoi (Pix3M), listed as CC-BY 3.0 on OpenGameArt: keep the credit, and say that the French
glyphs were added.
