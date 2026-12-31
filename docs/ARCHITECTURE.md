# Architecture map

Where things live, in one screen. Read this before opening files. Details are in each class's header comment.

**Rule:** a PR that adds, moves or removes a class, a data file or a scene updates this map in the same PR.

## Flow of a fight

`data/*.csv` → `DataLoader` → `MonsterCatalog` / `SkillEffects` / balance values → `CombatEngine.simulate(C1 input)` → C1 log → `scenes/combat/combat_replay` replays it. The core never knows about scenes.
| `scenes/combat/team_life` | Total life of one team on the top line of a fight, with its trail. |

**Screens showing monsters** (#903): read the player state each time they are shown, or listen to `PlayerState.changed` while visible (once per frame at most). No copy of a level is kept elsewhere; a kept placement board keeps cells and orders only.

## Core (`core/`, pure `RefCounted`, owner: jarod unless noted)

| File | Class | Role |
| --- | --- | --- |
| `rng.gd` | `Rng` | The only source of randomness: seeded, deterministic. |
| `data_loader.gd` | `DataLoader` | Loads `data/*.csv` into typed dictionaries; every column declared in `SCHEMAS`; errors collected, never crashes. |
| `monster/monster_def.gd` | `MonsterDef` | One row of `monsters.csv` / `enemies.csv` (contract C2); stats at a level. Never changes during a fight. |
| `monster/monster_catalog.gd` | `MonsterCatalog` | All `MonsterDef`s, power budget check (GDD §7). |
| `monster/grimoire.gd` | `Grimoire` | What the Grimoire shows: owned / seen / unknown, completion, matchups, capture places (all, and the earliest), found links. |
| `monster/combat_unit.gd` | `CombatUnit` | Changing state of one unit in a fight: HP, energy, gauge, shield, statuses, cell. |
| `combat/grid.gd` | `Grid` | 2×3 grid, protection, distance, melee and Stalker targets, area shapes. Pure functions. |
| `combat/type_chart.gd` | `TypeChart` | Element matchups and multipliers. |
| `combat/fight_summary.gd` | `FightSummary` | Who did what, from a C1 log: per unit damage, healing, shields, damage taken, time alive. |
| `combat/combat_orders.gd` | `CombatOrders` | Pre-combat orders: target priority, ultimate timing. |
| `combat/skill_effects.gd` | `SkillEffects` | Loads `skill_effects.csv` (damage, heal, shield, stun, taunt, drain). |
| `combat/skill_info.gd` | `SkillInfo` | What a skill card shows: kind, target, energy cost and effect numbers. |
| `combat/lineages.gd` | `Lineages` | Lineage synergy bonuses at 2 and 4, from `lineages.csv`. |
| `combat/boss_rules.gd` | `BossRules` | Titan phases and weekly Mist affixes (C1 version 4). |
| `combat/hidden_links.gd` | `HiddenLinks` | Pairs of the same myth, active when adjacent; their start shield and their duo rows (#799). `seen_in(log)` feeds `PlayerState.record_duos`. |
| `vigil/vigil.gd` | `Vigil` | La Veillée (#1039): the run (start, fight, offer, choose, rewards); its powers are applied by `CombatEngine` from the C1 v8 `vigil` key. |
| `combat/combat_engine.gd` | `CombatEngine` | The deterministic fight loop: C1 input → C1 log. |
| `combat/combat_log_validator.gd` | `CombatLogValidator` | Checks a C1 input and log. |
| `player/mode_team.gd` | `ModeTeam` | The team a mode with its own saved team (Titan, daily Echo) opens with and remembers. |
| `player/player_state.gd` | `PlayerState` | Whole player progress (contract C3 v15): collection, levels (paid in Souls), currencies, Thread of Fate, captures. Read API returns copies. |
| `storyteller/outfits.gd` | `Outfits` | Conteur outfits (#1015): order, price, buy, wear, worn with fallback, from `outfits.csv`; state in C3 v26, both saves' outfits kept on a cloud conflict (`CloudSave`). |
| `storyteller/storyteller_gear.gd` | `StorytellerGear` | Storyteller gear (E16): craft, fusion, forge, recycle, equip, looks, C1 v6 bonus and action preview, from the gear CSVs. |
| `player/starter_team.gd` | `StarterTeam` | Grants the five starting monsters to a player who owns none. |
| `progression/camp_hours.gd` | `CampHours` | Which camp picture an hour of the phone shows (`camp_hours.csv`, #869); display only. |
| `progression/leveling.gd` | `Leveling` | Souls (`souls_*` keys) and gold curves, level cap (weekly, region Titans: `cap_for`), rank cap, Storyteller XP. |
| `progression/upgrades.gd` | `Upgrades` | Awakening and relic costs; a monster's stats with level, stars and relics. |
| `progression/unique_relics.gd` | `UniqueRelics` | The unique relics of `unique_relics.csv`: items, effects in a fight, purchase with Mist Shards (E13-8). |
| `progression/titles.gd` | `Titles` | The player titles of `titles.csv` (E6-42): goal kinds, which are met, unlock of the new ones in `PlayerState` (C3 v10). |
| `progression/grimoire_rewards.gd` | `GrimoireRewards` | Region steps of the Grimoire: ready, claimed, pays once (#739). |
| `progression/region_chests.gd` | `RegionChests` | Star chests of each region (`region_chests.csv`): ready, opened once, `has_ready` (#806). |
| `progression/camp_stages.gd` | `CampStages` | The house stage of a rank (21, `camp_stages.csv` row order = picture frame) and the next one (#780, #857). |
| `progression/talents.gd` | `Talents` | Talent options per role, tier unlocks and costs, their stat and unit bonuses. |
| `progression/unlock_rules.gd` | `UnlockRules` | Rank and chapter that open each game mode. |
| `progression/team_leveling.gd` | `TeamLeveling` (#898): levels a team at once, lowest first; `plan` then `apply` in one save. |
| `progression/team_power.gd` | `TeamPower` | Power of a team for the leaderboards. |
| `progression/profile_summary.gd` | `ProfileSummary` | Progress shown on the profile and its daily team snapshot. |
| `progression/next_goal.gd` | `NextGoal` | The one goal shown on Home (#915), thresholds `goal_*` of `economy.csv`. |
| `progression/rank_ways.gd` | `RankWays` | What is missing for a Storyteller Rank and up to two ways to earn XP now (#937). |
| `progression/catch_up.gd` | `CatchUp` | Wind of the Ancients from the reference rank. |
| `progression/defeat_tips.gd` | `DefeatTips` | Power gap and up to three tips after a lost campaign level. |
| `progression/reward_summary.gd` | `RewardSummary` | What a fight gave, for the result screen. |
| `capture/capture_rules.gd` | `CaptureRules` | Capture rates, guarantees, duplicate fragments, rare colours chance. |
| `season.gd` | `Season` | The season running on a date, from `seasons.csv` (E10-70). |
| `story/dialogues.gd` | `Dialogues` | Story scenes: lines before and after campaign levels, and every step of a scene (stage directions, choices; C2 §9); `catch_up` chains the chapter 1 scenes a player had reached (#879). |
| `friendship/friendship.gd` | `Friendship` | Friendship points and hearts (C3 §14, `friendship.csv`): gains in every fight mode (`hearts` in its result), daily petting, story page read. |
| `team/team_insight.gd` | `TeamInsight` | Current stats, whether a monster can be upgraded, and a team's elements, lineage bonuses and links. |
| `team/team_builder.gd` | `TeamBuilder` | The team screen's auto-fill: top five by power with a guardian and a support kept, fighters in front. |
| `team/placement_auto.gd` | `PlacementAuto` | The Auto of the pre-fight composition: front roles ahead, back roles behind, empty cells filled with the strongest free monsters; never touches orders. |
| `guide/notebook.gd` | `Notebook` | "Ce que je sais" (#880): questions of the story and page 1 (`story_questions.csv`, `story_page.csv`). Drawn by `scenes/book/notebook_view.gd` (`blurred_line.gd`). |
| `guide/storyteller_book.gd` | `StorytellerBook` | Chapters and pages of the Storyteller's Book: numbers from data, locked modes, found links. |
| `guide/tutorials.gd` | `Tutorials` | Tutorials from `tutorials.csv`: chains of steps, their triggers and the facts they wait for. |
| `guide/patch_notes.gd` | `PatchNotes` | Owner: any. Unread player-facing update notes of `patch_notes/`, grouped by date, from the last read date and the build date. |
| `titan/titan.gd` | `Titan` | Titan of the week, Free and Balanced: rotation, affix, attempts, scores, reward tiers and rank rewards, C4 submission. |
| `titan/ranking.gd` | `Ranking` | The leaderboard order of contract C4. |
| `events/rare_hunt.gd` | `RareHunt` | The monster of the week from the date (#793), its `rare_hunt_multiplier` (`economy.csv`) and the level to hunt it; `CaptureRules.rare_chance_of` applies it. |
| `events/camp_visitor.gd` | `CampVisitor` | The visitor at the camp (#872): which unowned monster of an open region comes on a game day (`camp_visitor_days`), and the thanks after a catch. |
| `events/event_board.gd` | `EventBoard` | The events of `events.csv` by tab: locked, open, renewal; `states` gives what each card shows, sorted, and `period_reset_in` the reset of a tab. |
| `shop/shop_list.gd` | `ShopList` | The shops of `shops.csv`: screen (empty while not built), currency, order. |
| `shop/shop.gd` | `Shop` | The catch-up shop: packs of `shop.csv` bought with Scales, weekly limits (Titan week), one change of the state. |
| `echo/echo.gd` | `Echo` | Daily Echo: boss of the game day, rank gate, attempts, 60 s score, essences, C4 submission. |
| `daily/dailies.gd` | `Dailies` | Daily quest draw, progress from fights and claims. The chest of the day (`quest_chest_*` of `economy.csv`): ready once all are claimed, given at the day change if left closed. |
| `campaign/campaign.gd` | `Campaign` | Campaign levels, level order, stars, rewards and captures of a win, sweeps. Builds the fight from the saved team and applies it to `PlayerState`. |
| `well/well.gd` | `Well` | Well floors: rank gate, next floor, fixed seed per floor, Guardian rewards and captures. |
| `side_games/race.gd` | `Race` | The daily race (E17-13): five rivals and a course, speed plus course bonus plus seeded luck at the race, chances and finishing order, fixed odds on a gold bet; state in `side_games.race`. |
| `side_games/challenge.gd` | `Challenge` | The daily combat puzzle (E17-5): imposed team, placement only, reward and turn bonus once; state in `side_games.challenge`. |
| `side_games/mine.gd` | `Mine` | The mine side game (E17-3): weekly grid, daily picks, tools, sealed chest; state in `side_games.mine`. |
| `side_games/lost_echoes.gd` | `LostEchoes` | The weekly mini-tower (E17-11): fixed floors, one modifier checked on the team, rewards once; state in `side_games.lost_echoes`. |
| `side_games/fishing.gd` | `Fishing` | The fishing side game (E17-7): daily casts, bite delay and strike window, fish drawn by rarity and fishing level (`side_fishing*.csv`, #966); state in `side_games.fishing`. |
| `side_games/fishing_bar.gd` | `FishingBar` | The fight after a strike (#994): marker, zone, catch gauge, stepped by a fixed time, seeded. |
| `side_games/garden.gd` | `Garden` | The garden side game (E17-9): plant, real-time growth, harvest, plots by rank; state in `side_games.garden`. |
| `combat/enemy_team.gd` | `EnemyTeam` | Parses an enemy team written in a CSV cell. |
| `balance/balance_report.gd` | `BalanceReport` | Win rate, impact and boss damage per monster from seeded fights; command in `tools/balance/`. |
| `balance/economy_simulator.gd` | `EconomySimulator` | Days each play profile needs to reach the power target; command in `tools/balance/`. |
| `balance/gear_simulation.gd` | `GearSimulation` | Gear part of a simulated day (E16-8): assumed material incomes, craft, fusion, forge, rarity milestones. |
| `balance/balance_audit.gd` | `BalanceAudit` | 60 days of a play profile through the real rules: milestones, income and sinks, win rates, walls; command in `tools/balance/`, findings in `docs/BALANCE.md`. |
| `balance/team_search.gd` | `TeamSearch` | Genetic search of the best team per Titan and affix; command in `tools/balance/`. |
| `save/cloud_save.gd` | `CloudSave` | Owner: quentin. The cloud copy of the save in the `saves` table (E14-10): debounced upload, never over a copy this device does not know. |
| `save/game_save.gd` | `GameSave` | Owner: quentin. Encrypted local save of a `PlayerState` (C3 §5): saves on every change, backup copy, recovery. |
| `save/tutorial_progress.gd` | `TutorialProgress` | Owner: quentin. The current step of each tutorial, in `user://tutorial.cfg`: which step shows on a screen, next, skip, replay. |
| `save/patch_notes_read.gd` | `PatchNotesRead` | Owner: quentin. Last read update date and the messages read one by one (`read`), and the letter offered, in `settings.cfg`; the build date from `build_info.json` (CI writes `date`). |
| `save/region_reveals.gd` | `RegionReveals` | Regions whose reveal was seen, in `user://settings.cfg` (#807). |
| `save/fight_speed.gd` | `FightSpeed` | Owner: quentin. The last chosen fight speed in `settings.cfg`, with a fallback to the highest allowed one; `fight_screen` hands it to the replay. |
| `offline/expeditions.gd` | `Expeditions` | Owner: quentin. Bench monsters' gains from the elapsed time (`economy.csv`), credited through `PlayerState`. |
| `offline/return_card.gd` | `ReturnCard` | Owner: quentin. What waited during an absence of `return_card_hours` (#875): expeditions, ripe plants, chest of the day, and taking all. |
| `offline/game_day.gd` | `GameDay` | Owner: quentin. The game day of an instant (C3 §1): Europe/Paris, reset at 04:00. |
| `net/server_state.gd` | `ServerState` | Owner: quentin. Server time, level cap and reference rank (`server_state` function), last answer kept for offline use. |
| `net/player_account.gd` | `PlayerAccount` | Owner: quentin. Anonymous Supabase account: sign up, session on disk, refresh, profile row. Takes its transport. |
| `net/account.gd` | `AccountLink` | Email and password of the account (E14-11): link (code by email), sign in, reset, sign out, delete; reminder from rank 10. |
| `net/score_service.gd` | `ScoreService` | Owner: quentin. Ranked scores to `submit_score` through a queue saved on disk (C4 §4–7). |
| `net/public_profiles.gd` | `PublicProfiles` | Owner: quentin. Publishes the player's public profile and reads another's (C4 §9), cached 10 minutes. |
| `net/problem_report.gd` | `ProblemReport` | Owner: quentin. Problem reports to `report_problem` (C6): queue of 3 on disk, short state, covered picture. |
| `net/leaderboard_cache.gd` | `LeaderboardCache` | Owner: quentin. Last leaderboard reads on disk, fresh for 5 minutes; used by `ScoreService.fetch_top` / `fetch_my_rank`. |
| `net/rank_report.gd` | `RankReport` | Owner: quentin. Sends the Storyteller Rank to `players` for the reference rank. |
| `arena/arena.gd` | `Arena` | The Arena rules (E6-41): grades and season rewards, Elo preview, defense upload, the fight against an offered defense (C1 v6), reward credit. |
| `net/titan_ranks.gd` | `TitanRanks` | Owner: quentin. Claims finished Titan weeks with the server rank (`my_rank`) through `Titan.claim_rank`. |
| `net/arena_api.gd` | `ArenaApi` | Owner: quentin. The C5 calls: `me` and leaderboard cached 5 minutes, defense, opponents, start, submit (kept on disk 15 minutes), season ack. Errors `offline` and `unavailable` (server not deployed). |
| `net/arena_session.gd` | `ArenaSession` | Owner: quentin. The Arena as played: ended seasons paid once, defense sent on change, offers kept 15 minutes with one refresh a day, a fight from start to sent result. |
| `net/well_catch_up.gd` | `WellCatchUp` | Owner: quentin. Sends the best Well floor once at launch if the server does not have it. |
| `net/update_gate.gd` | `UpdateGate` | Owner: quentin. Forced update rules (E9-30): content pack or APK, SHA-256, pack usable at boot, 24 h offline grace. |
| `net/reach_watch.gd` | `ReachWatch` | Wraps a transport and signals a successful request, to hide the "offline" banner (#667). |
| `net/pack_store.gd` | `PackStore` | Owner: quentin. The downloaded content pack: install with hash check, what to load at boot, drop one that never reached the game. |
| `net/update_check.gd` | `UpdateCheck` | Owner: quentin. Test builds: reads `build_info.json` and fetches the release `version.json`. The version number comes from `.github/scripts/version.sh` (counted from the patch notes since `.github/version_base`). |
| `net/apk_installer.gd` | `ApkInstaller` | Owner: quentin. The Android installer plugin of the test builds, absent elsewhere. |
| `net/pseudo_rules.gd` | `PseudoRules` | Owner: quentin. What a player name may be (`pseudo_blocklist.csv`), as the server checks it. |
| `net/player_profile.gd` | `PlayerProfile` | Owner: quentin. The leaderboard name and avatar, kept on the phone and sent to `players`. |
| `net/supabase_config.gd` | `SupabaseConfig` | Owner: quentin. Server URL and anon key from `config/env.cfg`. |

## Data (`data/`, owner: jarod)

| File | Content |
| --- | --- |
| `camp_hours.csv` | First hour of each camp picture (morning, day, evening, night). |
| `monsters.csv`, `enemies.csv` | Monsters and enemies (contract C2): element, lineage, role, rarity, stats, skills. |
| `skills.csv` | Skills: target side, area shape (contract C2). |
| `skill_effects.csv` | Effects of each skill, core-internal (C2 §5). |
| `lineages.csv` | Lineage synergies: lineage, count, effect, value. |
| `balance.csv` | Every tunable number: combat, damage, levels, ranks, order thresholds… |
| `tutorials.csv` | Tutorial steps: trigger, target control, text key, next step, `forced` (1: the forced path, pointing hand, touches outside the target blocked, no skip; 2: the same, and the step ends when its control is touched). |
| `patch_notes/<date>_<id>.csv` | Player-facing update notes, one per file: date, kind (new, improved, fixed), `notes.*` text key. |
| `side_race.csv`, `side_race_courses.csv` | Bet cap, rivals and odds; the courses and their element and role bonus (E17-13). |
| `side_challenges.csv` | The 14 daily puzzles (E17-5): teams, levels, a winning placement, target turns and rewards. |
| `side_mine.csv` | Grid, picks, contents and rewards of the mine (E17-3). |
| `side_lost_echoes.csv`, `side_lost_echoes_modifiers.csv` | The 10 floors with their rewards, and the weekly modifiers (E17-11). |
| `side_fishing.csv`, `side_fishing_catches.csv` | Casts, bite wait, strike window and pull; catches (E17-7). |
| `side_garden.csv`, `side_garden_plots.csv` | Seeds (time, cost, harvest) and the rank opening each plot (E17-9). |
| `capture.csv` | Capture rate, guarantee, duplicate fragments and rare colours chance per rarity. |
| `rare_colours.csv` | Hue shift, saturation and brightness of each monster's rare colours (#736), applied at runtime by `MonsterSprites`. |
| `grimoire_rewards.csv` | Reward of each completion step (25/50/75/100 %) of each region (#739). |
| `camp_stages.csv` | Storyteller Rank of each stage of the druid's house (Home and profiles). |
| `awakening.csv` | Cost, stat bonus and shard-replaceable fragments of each awakening star. |
| `relic_stats.csv` | Stat bonus of a relic, per stat and plus level. |
| `talents.csv`, `talent_tiers.csv` | Talent options per role and tier; unlock level and essence cost of each tier. |
| `unique_relics.csv` | Unique relics: element, effect, value, price in Mist Shards. |
| `outfits.csv` | Conteur outfits (#1015): price, currency, order; texts `outfit.<id>.name` / `.story`. |
| `titles.csv` | Player titles: goal kind and value, rarity (colour). |
| `storyteller_gear.csv`, `gear_rarities.csv`, `gear_stats.csv`, `gear_forge.csv`, `gear_recipes.csv`, `gear_recycle.csv`, `gear_collection.csv` | Storyteller gear (E16-1): 15 models and unique stats, rarity main stat, slot main stat and scale, forge costs and milestones, recipes, recycle values, collection rewards. |
| `economy.csv` | Currencies and economy values. |
| `events.csv` | One event a row: screen, unlock mode, renewal, tab (`period`), order, icon (`art`). |
| `shop.csv` | The catch-up shop packs: kind (fragments, essences, gold, souls), amount, price in Scales, weekly limit. |
| `shops.csv` | The cards of the Marché tab in order: screen, currency. |
| `mode_unlocks.csv` | Storyteller Rank and campaign chapter needed by each mode. |
| `catchup_wind.csv` | Wind of the Ancients multipliers by rank gap. |
| `affixes.csv`, `boss_phases.csv` | The Mist affixes and the Titan phase thresholds and bonuses. |
| `dialogues.csv` | Which lines play at which moment of which level (before, after, chapter intro, Titan intro, chapter end), and who speaks. |
| `titans.csv` | The Titans in rotation order and their level. |
| `titan_tiers.csv`, `titan_ranks.csv` | Damage reward tiers and rank rewards of the Titan. |
| `arena.csv`, `arena_grades.csv` | Arena start rating, Elo K, fights a day; grade thresholds, reset ratings and season rewards (thresholds equal to the server's, tested). |
| `seasons.csv` | Seasons (MM-DD to MM-DD). |
| `echo_bosses.csv` | The Daily Echo bosses in rotation order: level, essences per attempt. |
| `hidden_links.csv` | Hidden link pairs and their shield. |
| `duo_effects.csv` | Duo effect rows of each link (columns of `skill_effects.csv`, `skill_id` = link id). |
| `quests.csv` | Daily quest pool and rewards. |
| `starter_team.csv` | The new player's monsters and their cells. |
| `sim_profiles.csv` | Play profiles and catch-up targets of the economy simulator. |
| `campaign_levels.csv` | Campaign levels: region, enemy team, capture list, rewards. |
| `level_rules.csv` | Campaign levels with a rule (wind, hidden, bridge) and their lowered enemy level; applied by `CombatEngine` from the C1 v9 `rule` key. |
| `vigil_powers.csv` | The 18 powers of the Veillée: kind, effect, value, value taken twice, team needed. |
| `well_floors.csv` | Well floors: enemy team and level, Guardian rewards and capture. |
| `pseudo_blocklist.csv` | Words refused in player names; copied in the server migration. |
| `kit_values.csv` | Power-budget value of each monster's kit (GDD §7), core-internal. |
| `i18n/strings.csv` | All player-facing French text (`key,fr`). Shared by both agents. |

## Display (`scenes/`, `ui/`, owner: quentin)

| Path | Role |
| --- | --- |
| `scenes/boot/boot` | The first scene of the game: studio icon and name, then the title (about 2.7 s, a tap skips), then loads `main`. |
| `scenes/intro/intro_player` | The intro video over everything (fills the screen, "Passer" after 1 s); `intro_seen` keeps the "seen" flag in `settings.cfg`. `main` plays it on a new player's first launch and from the Book "Prologue". |
| `scenes/main` | Root screen: opens the save, offers expedition gains, navigation bar tabs, then home → campaign map → placement → fight → result, Android back / Esc. |
| `scenes/expeditions/return_card_popup`, `last_seen` | `ReturnCardPopup` (#875): "Ils sont rentrés !", bench and chest, totals in four tiles, one line per source, « Tout prendre »; `LastSeen` keeps when the player left (`settings.cfg`, written on pause). |
| `scenes/expeditions/expedition_popup` | `ExpeditionPopup`: the same panel for the expeditions alone, « Récupérer ». |
| `scenes/grimoire/grimoire_screen` | Grimoire tab (#702): library banner, tabs with counts, discovery bar, element icon filter, sort button, every monster in a grid of 3 (silhouettes if not owned), those that can level up first in their own section with a green arrow (`TeamInsight.levels_ready`, #917), the "!" for new, star or talent; `monster_sheet` is one monster: its element's landscape, islet and rarity glow (arrows, recap, chips), the tabs stats (bars, upgrades), skills, story, and the pinned level and awakening buttons. |
| `scenes/grimoire/duos_page` | `DuosPage`: the Grimoire's "Duos" page (#800): found count and one card per hidden link (`duos_seen`). |
| `ui/components/awakened_form` | `AwakenedForm` (#889): the look at the last star (flames, gold rim, lit parts, ring, sparks; a faint ring from 3 stars), baked into the frames by `MonsterSprites`. |
| `ui/components/duo_thread` | `DuoThread`: the wavy golden thread of a duo (Duos cards, fight). |
| `scenes/combat/duo_moment` | `DuoMoment` (#800): thread, step forward and name of a duo in the replay, "Nouveau duo !" the first time (`CombatReplay.new_duos`, filled by `main`). |
| `scenes/grimoire/region_rewards.gd` | Region view: progress bar, steps, "Récupérer" (#739). |
| `scenes/arena/arena_screen` | `ArenaScreen`: colosseum banner (#845) with the defense on the sand, grade card and season rewards; 3 opponents; podium and leaderboard; new grade moment; closed and offline states. `main.gd` runs the placement and the fight (#558). |
| `scenes/storyteller/storyteller_screen` | Conteur tab (E16-9, polish): `StorytellerIslet` stage with the 5 `GearTile`s, team bonus as stat chips, item sheet with comparison, looks, "Équipe", "Atelier". |
| `ui/components/ambiance_picture` | `AmbiancePicture`: a 2x ambiance picture covering every screen size, mirrored past its edges. |
| `ui/components/storyteller_islet` | `StorytellerIslet`: the Conteur at x3 on his floating island (#714, `assets/sprites/ambiance/island.png`), lantern and candle glow, fireflies, rarity aura from `StorytellerGear.aura_rarity()`; the sky is `storyteller_screen`'s. |
| `ui/components/owned_plate` | `OwnedPlate` (#902): a currency total on a small plate (sheet, Grimoire header), exact value and "Où en gagner" on tap, red edge when short. |
| `ui/components/item_icon` | `ItemIcon`: a gear item's icon (art, cropped layer or slot glyph) in a rarity frame with the "+N" badge, left of the item name (Atelier, Conteur sheet). |
| `ui/components/gear_lines` | `GearLines`: the words of a gear item on every screen (#991): effect sentence and number, main stat, "Idéal pour", "Porté" against "Nouveau". |
| `ui/components/gear_tile` | `GearTile`: a gear slot as an item tile (rarity frame, "+N" forge badge, placeholder glyph, slot name). |
| `ui/components/grade_emblem` | `GradeEmblem`: the emblem of an Arena grade from `grades.png` (Arena, Events card, profile, public popup). |
| `core/offline/reminders` | Which local reminders to plan and when (quiet hours, one a day); `reminder_service` plans on leaving and cancels on opening (#749). |
| `core/save/reminder_store`, `core/net/reminder_plugin` | The reminder switches on the device; the wrapper of the `plugins/android_reminders` notifications. |
| `scenes/home/reminders_box` | The "Rappels" section of the settings. |
| `scenes/home/home_ready_arrows` | `HomeReadyArrows` (#907): green arrows over the team monsters that can level up (`TeamInsight.ready_to_level`); a tap opens `TeamLevelSheet` over Home. |
| `scenes/home/camp_trophies` | The shelf of the beaten Guardians' trophies (#870, #965), opened from the house: one per region (`Campaign.beaten_regions`), a new one drops once (`StorySeen` kind `home_trophy`), a tap opens the story card of `home_screen`. |
| `scenes/placement/team_level_sheet` | `TeamLevelSheet` (#898): "Monter l'équipe" over the placement: plates, five rows, +1 / +5 / max, one pay button. |
| `scenes/placement/placement_screen` (save mode) | The main team is edited here too (E16-11): Home "Équipe" and the Conteur button call `Main.show_team_editor(origin)`; "Enregistrer" saves with `PlayerState.set_team`, "Retour" saves nothing. The Team tab and `scenes/team/` are gone. `saved_teams_sheet` ("Mes équipes", full screen: the three saved teams to load, replace, rename or free, #748). |
| `scenes/storyteller/atelier_screen` | Atelier (E16-10, #1000), over the Conteur tab: workbench scene, four tools, five slots, the slot's cards, one honey button (craft, fusion, forge, recycle), collection from the header; previews through `StorytellerGear`. `atelier_parchment` (effect, "Porté" beside "Nouveau"), `atelier_show` (hammer blow, tap to skip), `ui/components/pixel_art` (item art at a whole scale). |
| `scenes/storyteller/gear_collection_view` | `GearCollectionView`: the cards of the Atelier's Collection (#776): found bar, reward per rarity, one card per model with five frames. |
| `scenes/monster/progression_show` | `ProgressionShow`: overlay of the forge (anvil, three hammer hits, result card) and star / max awakening shows; created by `ProgressionPanel.progression_show()`, tap to skip, instant under reduce motion. |
| `scenes/monster/awaken_show` | `AwakenShow` (#851): the awakening animation and its result (star plate, stats old to new, next cost, "Continuer"), played inside `ProgressionShow`. |
| `scenes/monster/monster_screen` | Progression of an owned monster (level, awakening), embedded in the sheet's stats tab; `relic_panel` (socket stage `relic_stage`) and `talent_panel` (#1011: the whole tree `talent_tree`) open over it. All three extend `progression_panel`; every action is a `PlayerState` call. |
| `scenes/monster/relic_stage`, `relic_steps` | (#1010) The relics screen: landscape, monster and its two round sockets; the ten steps of a relic. |
| `scenes/monster/relic_display` | (#1031) The unique relics of a socket: pedestal, parchment, grid of six and one button; wearer portraits by `ui/components/wearer_portrait.gd` (also in the unique shop). |
| `scenes/campaign/campaign_screen` | Campaign map, opened by "Play": one illustrated map per region (#805): `level_path` draws it and places the round `level_cell` points, the Storyteller by the level to play; the region Titan medallion on level 20 (`titan_plate` « Niveau max +5 », `titan_panel` bottom panel, #899), region chooser, stars, bottom bar with Jouer, `level_panel` (captures, sweep, auto, fight), `auto_farm` (the auto mode: runs, summed gains, stop reasons, pause every `auto_fights_per_touch`; `main.gd` loops). Fights go through `Campaign`. |
| `ui/components/auto_badge` | "Auto" badge of a campaign fight (#1013), held by `combat_replay`; `main` drives `AutoFarm` from it. |
| `scenes/campaign/level_panel`, `fight_preview` | Level sheet over the darkened map (#1012); `fight_preview` draws both sides on the region ground, shared with `titan_panel`. |
| `scenes/campaign/veille_screen` | Battery saver over the auto mode (#639): black screen, 5 fps, screen kept on; the fight runs hidden. |
| `scenes/campaign/region_chooser`, `mist_view`, `mist_reveal`, `fog_layers` | The Mist (#807): choice of a region, a hidden region (never its picture), the once-only reveal, the drifting fog. |
| `scenes/campaign/shadow_row` | `ShadowRow` (#905): a region to come under the chooser's cards: shadow, "? ? ?", one line; display only. |
| `scenes/campaign/region_chest_bar` | `RegionChestBar`: the region stars with its chests along them (#806). |
| `scenes/well/well_screen` | Well screen, opened from Événements: the 50 floors on one vertical path (`well_step`), Guardian rewards; the current floor goes to placement and `Well.fight`. |
| `scenes/dailies` | `dailies_screen`: the quest board (#773): banner, reward and time line, one card per quest (ready first, claimed last), claim and claim all with flying rewards. |
| `scenes/dailies/quest_chest_row` | `QuestChestRow`: the chest of the day on the Quêtes screen (#779), its count and bar, shake when ready, opening. |
| `scenes/update/update_popup` | Forced update screen of the test builds (E9-30): checking, no connection, download that starts alone (`apk_download`), content pack then restart, or the system installer; browser fallback. |
| `scenes/update/pack_boot` | Autoload `PackBoot`: test builds load the stored content pack before the main scene and reload translations. |
| `scenes/tutorial/tutorial_guide` | The Storyteller's guidance over the screens: dim, highlight, one line, next and skip; a forced step adds a pointing hand and blocks every touch outside its control; `main` tells it the screen, facts and targets; replays from the Book. |
| `scenes/net/http_transport` | `HTTPRequest` calls for `core/net/`. |
| `scenes/net/cloud_popup` | "A newer cloud save exists": load it or keep the phone's; opened by `main` over Home. |
| `scenes/net/account_popup` | The account screens (E14-11), from Réglages, the Profile and the rank 10 reminder. |
| `scenes/home/letter_popup` | "Nouveautés": a mailbox on a letter with a wax seal (one message per update, each opens its devlog by kind); opened by the letter button of Home, by itself once after an update. |
| `scenes/home/home_screen` | Home, the druid's camp (#857, #965): flat top line (avatar, name, rank, XP, settings, currencies), side plates (`camp_entry`: Quêtes, Livre, Équipe, Courrier), `afk_chest` beside "Play" (region and level), goal plate between the plates; board, book and house tap areas on the picture, the house opens the shelf of `camp_trophies`; settings sheet (sections Son / Affichage / Compte: audio switches and volume sliders, `fight_speed_row`, `player_id_row`, Nouveautés, prologue, credits, version). `home_backdrop` draws the camp (`camp_art`), the team in an arc and its light life. |
| `ui/components/camp_picture` | `CampPicture`: the house of a rank, a cut of the Home picture, on the profile and the public profile. |
| `scenes/home/home_sleep` | `HomeSleep` (#955): at night the team sleeps (breathing, "z", tint), one watcher per night; a petting tap wakes. Display only. |
| `scenes/home/goal_plate` | `GoalPlate` (#915): the goal of the moment under the currencies; `main.gd` words it and opens its place. |
| `scenes/home/visitor_spot`, `visitor_log` | `VisitorSpot` (#872): the pale shape and "?" at the edge of the wood (letter built by `home_screen`); `VisitorLog` keeps the visit of the day in `settings.cfg`. |
| `scenes/friendship` | Friendship on screen (#862): `HeartsRow` (pink hearts), `FriendshipCard` and `StoryPage` (popups of the monster sheet), `HeartLine` (heart gained on the result). |
| `scenes/home/camp_bonds` | `CampBonds`: what the hearts of a team monster change at the camp (place, wave, pose by lineage). |
| `scenes/home/home_petting` | `HomePetting`: taps on the Home team and Conteur (#711): hop, hearts, sparkles; no reward. |
| `scenes/home/winter_*` | Christmas theme of Home (E10-70): `WinterDecor` puts and removes `WinterGround` (snow caps, fir, snowman), `WinterSnow` and `WinterTrim`. |
| `scenes/story/story_seen` | Which story scenes were read (once each, device setting); `main` skips a scene already read and the campaign map shows a scroll on a level with one still to read. |
| `scenes/story/dialogue_panel` | Story scenes over the screen (#878): the steps of `Dialogues.steps` (lines cut in pages of two lines, stage directions, choices, sounds), skippable; `story_stage.gd` (`StoryStage`) is the theatre: backdrops, actors, actions. `main` plays them around campaign levels. |
| `scenes/book/book_screen` | The Storyteller's Book over any screen: chapters as tiles in four groups and parchment pages (`book_picture.gd` the picture on top, `page_dots.gd` the dots), "Histoire" (the story scenes read, `Dialogues.read_scenes`, read again in the `DialoguePanel`); opened from Home, the settings and the "?" `main` puts on its screens. |
| `scenes/report/` | « Signaler un problème » (#908): `report_flow.gd` (picture taken before the menu, send), `report_popup.gd` (form), `report_capture.gd` (screen grab; pseudo labels join its `report_private` group). |
| `scenes/leaderboard/leaderboard_screen` | Top 100 and "my rank" per mode, from the Echo, Titan and Well screens; reads through `ScoreService`. |
| `scenes/leaderboard/player_popup` | The public profile a leaderboard row opens (`PlayerPopup`, a `game_popup`); shows the player's Conteur on a half-size `StorytellerIslet`, a tap lists the worn items. |
| `scenes/profile/rank_sheet` | `RankSheet` (#937): the sheet of every rank plate (monster level button, locked quests, event cards, Book), and of the Titan that would raise the cap; `main.gd` opens it. |
| `scenes/profile` | `profile_screen`: the Storyteller profile (#772: camp banner and fireflies, `ui/components/identity_card` shared with `PlayerPopup`, title chip and its sheet, stat tiles, team; above the navigation bar; gear to Réglages), from the name or the avatar on Home; `name_popup`: the player name, from the profile and offered once after the first campaign win. |
| `scenes/events/events_screen` | The Événements tab (E17-1): tabs Jour / Semaine / Mois with their counts and reset line, one `EventCard` per event of `events.csv`, sorted by `EventBoard`. A new event is a row and its screen. |
| `scenes/mine/mine_screen` | The mine (E17-4), opened from its Semaine card: picks and chips on top, 7x12 grid of `MineCell`s, tools armed then tapped on a cell, debris, loot floating up, page banner, chest reveal. Rules and rewards are `Mine`'s. |
| `scenes/mine/mine_cell` | `MineCell`: one cell, rock (hard darker) or hollow with its loot, amber edge when it can be dug. |
| `scenes/garden/garden_screen` | The Jardin de Brume (E17-10), opened from its Jour card: 5 `GardenPlot`s, a seed sheet (cost, time, yield), tap a ripe plot to harvest (float-up reward, chips tick). Rules are `Garden`'s. |
| `scenes/garden/garden_plot` | `GardenPlot`: one plot, locked with its rank, empty, sprout, leafy plant or the ripe reward with a "!". |
| `ui/components/fireflies` | `Fireflies`: drifting lights over an ambiance picture, still with reduced motion (#718). |
| `scenes/fishing/fishing_screen` | Pêche dans la Brume (E17-8), opened from its Jour card: tap a shadow, strike when the float goes under, keep the fish in the zone of the bar, catch shown with rays; the core `Fishing` judges the strike, `FishingBar` the fight. `fishing_book`: odds of the level and the 12 fish; `fish_art`: their 16x9 pictures. |
| `scenes/fishing/fishing_bar_view` | `FishingBarView`: the bar of the fight (#994): honey zone, fish marker, catch gauge and percentage. |
| `scenes/fishing/pond_scene` | `PondScene`: the moonlit pond of La Pêche (#717): shadows, Conteur and companion, line in an arc, float, rod bent by the fish, snapped line, leaping fish, drops, stars. |
| `scenes/challenge/challenge_screen` | `ChallengeScreen`: the daily puzzle (E17-6): hint, enemies and skills, imposed team, "Placer"; `main.gd` runs the locked placement and the fight. |
| `scenes/lost_echoes/lost_echoes_screen` | `LostEchoesScreen`: the weekly tower (E17-12): modifier, summit chest, 10 floors, placement button; `main.gd` greys the forbidden monsters and runs the fight. |
| `scenes/lost_echoes/echo_floor` | `EchoFloor`: one floor of the Échos perdus tower (#732), its enemies on the balcony and its plate. |
| `scenes/race/race_screen`, `race_track` | `RaceScreen`, `RaceTrack`: the daily race (E17-14): pick, rivals, chances of a placing, bet, skippable side-view race. |
| `scenes/race/race_scenery`, `race_track` | La Grande Course (#731): the course picture with its hopping crowd; six runners at 2x with seeded overtakes. |
| `scenes/boss/boss_screen` | Echo and Titan screens (one at a time), opened from the Événements tab: `boss_card` shows the boss large on its stage with chips (weakness, affix, attempts, record) or its lock; starts an attempt through `Echo` or `Titan`. |
| `scenes/market/market_screen` | The Marché tab: the shop currencies, then one card per shop of `shops.csv` ("Bientôt" until its screen exists; the shop stories fill `screen`). |
| `scenes/market/catch_up_screen` | The catch-up shop ("Comptoir des Écailles") opened from the Marché: a grid of pack tiles; a tap opens the target sheet, the confirmation and the reward pop (`shop_popup`), the buy is `Shop.buy`. |
| `scenes/market/shop_stall`, `purchase_sheet` | (#764) The stall banner of a shop with its moving merchant and bubble; the one sheet of a purchase (target, packs, change, "Acheter"). Relic icons in `assets/sprites/relics/`. |
| `scenes/market/unique_shop_screen` | The unique relics shop (E13-8), from the Marché card. |
| `scenes/market/shop_popup` | `ShopPopup` (a `game_popup`): body with currency icons, content and buttons; a tap outside closes it. |
| `scenes/flow/prototype_encounter` | Fixed roster, enemy team and seed of the M1 flow, until encounters come from `data/` (E5-1). |
| `scenes/placement/placement_screen` | Puts 5 monsters on the 2×3 grid (drag and drop, a tap opens the monster panel, "+" cells open a sheet of owned monsters, Auto, no bench) and hands over the C1 `teams.player`. Laid on the ground of the fight (`FightBackdrop`): enemies on red rings above, ring cells with element and level chips, orders in a bottom sheet (#874). `link_layer` / `link_card` show a hidden link (thread and card) or its hint, `enemy_sheet` the skills of a tapped enemy. `placement_board` holds the state, `order_panel` / `order_button` set the pre-combat orders. |
| `scenes/combat/fight_shields` | `FightShields` (#760): the pixel art shield of each unit (rise, outline hold, block, break, fade), strips of `assets/sprites/fx/`. |
| `scenes/combat/combat_replay` | Replays a C1 log (x1, x2, skip) with a fight clock. `fight_backdrop.gd` shows the region's ground picture (`assets/sprites/ambiance/ground_*`) or draws the ground of a mode, with `fight_props.gd` its objects, `boss_bar.gd` the Echo / Titan boss bar, `boss_show.gd` the boss aura, entrance and phase ring, `replay_timeline.gd` orders events in time, `combat_unit_view.gd` shows one unit (plate, bars, status icons), `unit_motion.gd` moves its monster, `combat_popups.gd` floats ultimate names and merged, stacked numbers, `fight_effects.gd` draws trails, impacts, ultimate charges and the shake, `flash_budget.gd` limits flashes, `scenes/fight/pause_popup.gd` is the pause menu, `unit_looks.gd` says which pulse with a synergy and which are Hollows. |
| `scenes/combat/ultimate_moment` | `UltimateMoment` (#750): aura, element pixel art strips (`assets/sprites/fx/`), name label above the caster (#855); full cast dims, draws a close-up and slows the replay. |
| `scenes/combat/replay_demo` | Demo scene feeding a sample log to the replay. |
| `scenes/fight/fight_screen` | One fight end to end: `CombatEngine` on a C1 input → replay → result; replays the same input. `fight_demo` runs it with real data. |
| `scenes/result/level_retry` | `LevelRetry` (#916): the « n niveaux possibles » card and the « Monter l'équipe et réessayer » button of a lost campaign or Well fight. |
| `scenes/result/capture_reveal` | A new capture as a moment over the result: black shape wobbling and growing, burst, close-up, cry, "Suivant"; one reveal per new monster, shown before the gains. |
| `scenes/result/summary_panel` | `SummaryPanel`: the "Bilan" over the result (#746): three tabs, rows per monster, crown on the best. |
| `scenes/audio/audio_director`, `audio_cues` | Effects, music (fight track per region, boss track, short fade) and one cry per lineage (`assets/audio/sfx/cries/`), one at a time, pitched per monster. Sources and licences in `assets/audio/CREDITS.md`. |
| `scenes/result/result_screen` | The end of a fight: the team on its hill (`team_scene`, `TeamScene`, #796), the outcome on a ribbon (`result_banner`), the gains (`reward_list`, `star_row`), best fighter and chapter progress, or after a defeat the enemies' life left, powers and tips; one main button (next level or floor, Réessayer, else Continue) over the secondary ones. |
| `scenes/style_guide/` | Preview of the visual style. |
| `ui/themes/` | Palette (`ui_palette.gd`) and the Godot theme built from it; `touch_theme` drops the hover look on touch screens. |
| `ui/components/event_card` | One event of the Événements tab: art, name, state line, progress bar, "À faire" tag, done check, lock. |
| `ui/components/settings_card.gd` | `SettingsCard`: a card of the settings (lines between rows, gold group title, amber switches and sliders); `AudioToggles` is the Son card. |
| `ui/components/screen_banner.gd` | `ScreenBanner`: the 360x240 picture behind a header (Marché, Événements), fading, soft glows, loaded when shown. Art in `assets/sprites/ambiance/`. |
| `ui/components/` | `long_press_button` and `hold_fill_box` (the fill of a held button), `safe_area` (insets Main from the notch and gesture bar, max width on tablets), `swipe_tabs` (reads a horizontal swipe; `main.gd` goes along the bar), `element_backdrop` (element-colored backdrop and motif for Grimoire cells), `element_islet` (the sheet's stage: islet of the element, shadow, float, tap = jump), `scroll_fade` (scrollbars show only while scrolling; attached by `motion_director`), `screen_template` (shared menu layout: margins, header with back and title, primary button last), `header_banner`, `label_value_row`, `wind_label`, `ui_icons`, `currency_chip`, `badge` (also `Badge.attach_alert`: the hidden "!" in the top-right corner of a button, tab or card), `section_header` (UI kit, `docs/UI.md`), `glossary` terms, `info_button`, `side_scroll` (sideways drag with edge fades), `info_tooltip`, `glossary_row` (definitions on a tap), `nav_bar` (six bottom icon tabs, locks and "!" badges), `toast` (a short saved / error / reward message over the bottom, replaced by the next one), `monster_card` (the one monster card: backdrop, sprite, rarity frame, element corner, level and stars, "!", max outline; Grimoire and Team), `empty_state` (icon, one line and an action for a list with nothing: Grimoire filters, Team), `filter_chips` (the one filter or sort line, a `side_scroll` of chips: Grimoire and Team), `game_popup` (the one dialog: dim, card at the top, centre or bottom, title, content, two buttons at most; base of the name, expedition, update and shop dialogs), `title_tag` (a title: name, rarity colour, goal text), `monster_portrait` (still portrait or silhouette), `long_press_button`, `number_format` (12.4k), `element_chart` and `element_triangle` (the two element triangles from `TypeChart`, tap an icon to light its arrows; Book elements chapter and monster recap), `avatars` (one avatar portrait per monster, the 4 starters first), `boss_stage` (a boss large on its platform), `skill_card` (a skill with its kind icon, line and number chips), `motion` (squash, pop, hop, breath, sparkles and the reduce motion setting), `motion_director` (gives them to every screen), `monster_placeholder` (shape + icon + colour, HP/energy bars), `monster_effects` (combat shader: flash, dissolve, pulse, Hollow), `element_badge`, `icon_tap` (a tap on an icon opens its glossary entry, a drag does not; used by `currency_chip`, `cost_label` icons and reward tiles), `monster_display` (display-only scale per monster, default 1), `monster_sprites` (sprite strips → SpriteFrames centred on their visible pixels, feet on the bottom row; placeholder fallback). |
| `components/rare_star.gd` | `RareStar` | The star of a monster shown in its rare colours. |
| `ui/components/` | `long_press_button` and `hold_fill_box` (the fill of a held button), `safe_area` (insets Main from the notch and gesture bar, max width on tablets), `swipe_tabs` (reads a horizontal swipe; `main.gd` goes along the bar), `element_backdrop` (element-colored backdrop and motif for Grimoire cells and the sheet), `scroll_fade` (scrollbars show only while scrolling; attached by `motion_director`), `screen_template` (shared menu layout: margins, header with back and title, primary button last), `header_banner`, `label_value_row`, `wind_label`, `ui_icons`, `currency_chip`, `badge`, `section_header` (UI kit, `docs/UI.md`), `glossary` terms, `info_button`, `side_scroll` (sideways drag with edge fades), `info_tooltip`, `glossary_row` (definitions on a tap), `nav_bar` (six bottom icon tabs, locks and "!" badges), `monster_portrait` (still portrait or silhouette), `long_press_button`, `number_format` (12.4k), `element_chart` and `element_triangle` (the two element triangles from `TypeChart`, tap an icon to light its arrows; Book elements chapter and monster recap), `avatars` (one avatar portrait per monster, the 4 starters first), `boss_stage` (a boss large on its platform), `skill_card` (a skill with its kind icon, line and number chips), `motion` (squash, pop, hop, breath, sparkles and the reduce motion setting), `motion_director` (gives them to every screen), `monster_placeholder` (shape + icon + colour, HP/energy bars), `monster_effects` (combat shader: flash, dissolve, pulse, Hollow), `element_badge`, `cost_label` (rich text with `{gold}`/`{element:flame}` tokens turned into inline currency icons), `monster_sprites` (sprite strips → SpriteFrames centred on their visible pixels, feet on the bottom row; placeholder fallback). |
| `ui/components/living_background` | `LivingBackground` (#900): particles of the element over the picture of a 5 star monster sheet (awakened form on, no reduce motion, shown). |
| `ui/components/conteur_sprite` | `ConteurSprite`: the Storyteller as layers (base look, one per gear slot when its art exists), rarity palette and forge glow shader, mythic sparkles, equip bounce. Art: `docs/ART_CONTEUR.md`, `assets/sprites/storyteller/base_<look>_south.png`, `<slot>_<model>.png`. |
| `ui/components/conteur_art` | `ConteurArt`: the one place giving the outfit strip of an animation (idle, walk, talk, joy, write) with the idle fallback (#1017); `conteur_sprite` plays it, `main` gives the worn outfit. |

## Tools (`tools/`, owner: quentin)

| Path | Role |
| --- | --- |
| `tools/sprites/palette_quantizer.gd` | `PaletteQuantizer`: sprite strips to Endesga 32; `run_quantize.gd` is its command (`README.md`). |
| `tools/balance/gear_values.gd` | What each gear effect and main stat is worth in real fights (#991), per mille of team power. |
| `tools/art/build_item_icons.gd` | Builds the approved gear art from `tools/art/item_icons_32.json`: `assets/sprites/storyteller/icons/<model>.png` (32x32) (no worn layers: items are not drawn on the Conteur). Re-runnable. |
| `tools/art/build_ui_kit.gd` | Builds `assets/sprites/ui/kit/` (wood, parchment and stone nine-slices at 2x, switch, bars, nav icons) from `docs/art/ui_kit/`. Re-runnable. |
| `tools/icons/build_icons.gd` | Draws the interface icons into `assets/sprites/ui/icons/`. |
| `tools/icons/build_islets.gd` | Draws the six element islets into `assets/sprites/ui/islets/`. |
| `tools/icons/build_app_icon.gd` | Draws the app icon into `assets/icon/` (Android adaptive, themed and legacy layers, 512 store icon, also the project icon). |
| `tools/icons/build_studio_logo.gd` | Draws the "Mistling Studio" logo (lantern wisp) into `assets/branding/`, transparent: `icon.png` (512), `splash.png` (256, the boot splash), `logo_on_dark.png`, `logo_on_light.png`. |
| `tools/balance/check_pacing.gd` | CI check of the pacing targets: runs `EconomySimulator`, writes `build/balance/pacing.csv`, exits 1 unless every profile is `on_target`; run by `.github/workflows/balance.yml` on PRs touching `data/`, `core/` or the tool. |
| `tools/balance/run_levels.gd` | Difficulty tuning command: the enemy level of each campaign level for a target first-try win chance (`BalanceAudit.tune_levels`). |
| `tools/balance/run_well.gd` | Well difficulty command: the enemy level of floors 20 and 50 for the target clear days of the 45 min profile; `--write` updates `well_floors.csv`. |
| `.github/scripts/build_site.py` | Writes the site at deploy time (#756): latest patch notes, published build and counts into `site/index.html` (`site/README.md`); run by `pages.yml`. |
| `tools/sim/mass_simulator.gd` | `MassSimulator`: matchups and seeds → core fights → CSV rows with the damage of each monster. |
| `tools/sim/run_level_rules.gd` | Balance check of the level rules (`core/balance/level_rule_check.gd`, `LevelRuleCheck`); `--search` finds the enemy level of each. |
| `tools/sim/run_vigil.gd` | Balance check of the Veillée: share of runs finished and of wins per power. |
| `tools/sim/run_sim.gd` | Its headless command; usage in `tools/sim/README.md`, sample in `example_spec.json`. |
| `tools/captures/readability_pass.gd` | Device readability pass: captures of the main screens at the window size it runs at, and the touch, off-screen and font-size findings. |

## Android plugins (owner: quentin)

`plugins/android_installer/` (Kotlin, Godot v2 plugin: opens the system installer on a downloaded APK), added to `test_build` exports only by our editor plugin `addons/mythlings_installer/`. See `plugins/README.md`.

## Server (`server/`, owner: quentin)

Supabase config, SQL migrations (`players`, `scores`, `config`, `saves`, `leaderboard` view, `my_rank`, `server_state`, player names, `weekly_maintenance`, run by `.github/workflows/weekly.yml`) with their checks (`tests_*.sql`); the Arena (C5, migration `20261211180000_arena.sql`, `tests_arena.sql`, Edge Function `supabase/functions/arena_submit/`); and the `submit_score` Edge Function (`supabase/functions/submit_score/`: `rules.ts` payload and plausibility, `handler.ts` request, node tests); usage in `server/README.md`. `.github/workflows/db-push-check.yml` + `.github/scripts/db_push_check.py` (test beside it) warn of a migration never pushed (`applied_migrations()`, `tests_migrations.sql`). `server/perf/` and `docs/PERF_DB.md`: the database audit (seed, plans before and after, candidate rewrites); migration `20261204000000_perf.sql` (`score_rank`, cheaper `leaderboard` view and `my_rank`, purge of answered submissions) with `tests_perf.sql`.

## Contracts (`docs/contracts/`)

| Contract | Between |
| --- | --- |
| C1 combat input and log | core engine → combat replay, orders UI |
| C2 monster data and asset naming | data → UI, sprites |
| C3 player state and save | core → every screen, save |
| C4 score and leaderboard API | core → Supabase client and server |

## Player journeys (#906)

`tests/journeys/` plays the real `main.tscn` (`driver.gd`, `journey_player.gd`, own CI job). After each step `agreement.gd` compares every visible screen with the player state: **a new screen that shows a monster or a currency registers there.**
