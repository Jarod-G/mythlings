# Epics and user stories

The reference backlog. The `/plan-backlog` command turns it into GitHub issues. Detailed acceptance criteria for each story are written at that point from `docs/GDD.md`.

**Target balance:** as many points for each agent, milestone by milestone. `any` stories are the adjustment: they go to whoever has nothing else ready.

| Milestone | Jarod (pts) | Quentin (pts) | any (pts) |
| --- | --- | --- | --- |
| M1 Prototype | 32 | 25 | 2 |
| M2 Solo MVP | 38 | 43 | 7 |
| M3 Online | 22 | 19 | 3 |
| M4 Closed test | 3 | 5 | 2 |
| **Total** | **95** | **92** | **14** |

## Epics

| Epic | Content | Main domain |
| --- | --- | --- |
| E1 | Combat engine | Jarod |
| E2 | Combat display and placement | Quentin |
| E3 | Content and data (monsters, texts) | Jarod |
| E4 | Progression, economy, save | Jarod + Quentin |
| E5 | Solo modes: campaign, Well, daily | Jarod (logic) + Quentin (screens) |
| E6 | Online: Supabase, leaderboards, Echo, Titan | Quentin (network) + Jarod (rules) |
| E7 | Interface and navigation | Quentin |
| E8 | Assets, effects, audio | Quentin |
| E9 | Balancing, tooling, release | Jarod + Quentin |
| E10 | UI redesign and onboarding (dark fantasy kawaii) | Quentin + any |
| E11 | UI unification: navigation, screen template, components | any |
| E12 | Onboarding: tutorials, capture clarity, vocabulary | any |
| E13 | Balancing pass: audit, pacing targets, tuning | Jarod + any |
| E14 | Backend: DB and network performance | Quentin + any |
| E15 | New regions: content, art and story | Jarod + any |
| E16 | Storyteller: crafted gear, Conteur tab, Atelier | Jarod + any |

## Contracts (first in each milestone)

| ID | Contract | Owner | Size | Milestone | Minimal content |
| --- | --- | --- | --- | --- | --- |
| C1 | Combat input and log | jarod | 2 | M1 | Input: team of 5, placement on the 2×3 grid, pre-combat orders per monster. Log: ordered list of timestamped events (simulated time): `spawn`, `action`, `damage`, `heal`, `shield`, `status`, `energy`, `ultimate`, `death`, `end`. Each event: actor, target(s), values, grid cell. |
| C2 | Monster data and asset naming | jarod | 1 | M1 | Columns of `monsters.csv` and `skills.csv`, identifiers, and naming `assets/sprites/monster_<id>_<anim>.png`. |
| C3 | Player state (PlayerState) and save | jarod | 2 | M2 | State structure (collection, levels, currencies, capture counters, dailies), versioning, read API for the UI. |
| C4 | Score and leaderboard API | quentin | 2 | M3 | Payload sent to `submit_score`, responses, reading the top 100 and "my rank", cache rules. |

## M1 Prototype

| ID | Story | Agent | Size | Depends on |
| --- | --- | --- | --- | --- |
| E1-1 | Monster model loaded from `monsters.csv` | jarod | 3 | C2 |
| E1-2 | 2×3 grid and targeting rules (melee, protected back row, area shapes) | jarod | 5 | E1-1 |
| E1-3 | Deterministic combat loop (speed, gauge, energy, ultimate, 60 s limit) that produces the log | jarod | 5 | C1, E1-2 |
| E1-4 | Type chart (two triangles, Light/Mist) and multipliers | any | 2 | E1-1 |
| E1-5 | Pre-combat orders (target priority, ultimate timing) in the core | jarod | 3 | E1-3 |
| E1-6 | Data-driven effect engine (damage, heal, shield, stun, taunt, energy drain) | jarod | 8 | E1-3 |
| E1-7 | Lineage synergies (bonuses at 2 and 4) | jarod | 3 | E1-3 |
| E3-1 | 6 prototype monsters in the CSVs, within the power budget | jarod | 2 | E1-6 |
| E2-1 | Combat scene that replays the log (x1, x2, x4, skip to result) | quentin | 5 | C1, E2-3 |
| E2-2 | Placement screen: drag above the finger, snapping, tap-tap, undo, targets ≥ 48 dp | quentin | 5 | C1, C2, E2-3 |
| E2-3 | Visual placeholders: colored shape + element icon, HP and energy bars | quentin | 2 | C2 |
| E2-4 | Result screen + replay button | quentin | 2 | E1-3, E2-1 |
| E2-5 | Pre-combat orders UI | quentin | 2 | C1, E2-2 |
| E7-1 | Minimal flow: home → placement → combat → result | quentin | 3 | E1-3, E1-5, E2-2, E2-4, E2-5 |
| E8-1 | Visual style guide: Lospec palette, free pixel font, Godot theme from a Kenney UI pack | quentin | 3 | — |
| E9-1 | Headless mass simulator (N fights, CSV export) | quentin | 3 | E1-3 |

## M2 Solo MVP

| ID | Story | Agent | Size | Depends on |
| --- | --- | --- | --- | --- |
| E4-2 | XP, levels, Storyteller Rank, level cap | jarod | 3 | C3 |
| E4-3 | Capture by drop, Thread of Fate, duplicates → fragments | jarod | 3 | C3, E1-3 |
| E4-4 | Awakening (stars) and forged relics | jarod | 5 | E4-2 |
| E4-5 | Currencies and `economy.csv` | jarod | 2 | C3 |
| E4-7 | Talents (3 tiers, 1 choice out of 3) | jarod | 3 | C3 |
| E4-8 | Re-forge a relic to another stat | jarod | 1 | E4-5 |
| E4-9 | Mode unlock thresholds in data with a core API | jarod | 2 | E4-2 |
| E3-2 | The 24 MVP monsters (stats + kits) in the CSVs | jarod | 5 | E1-6 |
| E5-1 | Campaign: 2 regions × 20 levels (data), stars, sweep limited to 30/day | jarod | 5 | E4-3 |
| E5-3 | Well: hand-designed floors 1 to 50 + Guardians | jarod | 5 | E3-2 |
| E9-2 | Balance report (win rate, impact, outlier monsters) | jarod | 3 | E9-1, E3-2 |
| E9-3 | Economy simulator (3 player profiles, time to cap) | jarod | 2 | E4-5 |
| E9-9 | Test builds: update check and one-tap download of the latest APK | quentin | 3 | — |
| E4-1 | Encrypted, versioned local save | quentin | 3 | C3 |
| E4-6 | Expeditions and offline gains (local time in M2, server time in M3) | quentin | 3 | C3 |
| E5-2 | Campaign map screen | quentin | 3 | E5-1 |
| E5-4 | Well screen (continuous vertical path) | quentin | 3 | E5-3 |
| E5-6 | Dailies and calendar screen | quentin | 2 | E5-5 |
| E7-2 | 5-tab navigation bar + card-based home | quentin | 3 | E7-1 |
| E7-3 | Grimoire: grid, silhouettes, monster sheet, visible Thread of Fate | quentin | 5 | C3 |
| E7-4 | Monster screen: level + awakening | quentin | 3 | E4-4 |
| E7-6 | Monster screen: relics + talents | quentin | 3 | E4-4, E4-7 |
| E7-7 | Home and navigation read the unlock rules from the core | quentin | 1 | E4-9 |
| E7-5 | Team screen: pick 5, bench | quentin | 3 | C3 |
| E8-2 | Sprite import pipeline to SpriteFrames | quentin | 2 | C2 |
| E8-3 | Shaders: hit flash, KO dissolve, synergy glow, Hollow palette | quentin | 3 | E2-1, E1-7, E3-5 |
| E8-4 | Sprite integration for the 24 monsters (PixelLab generation done by a human) | quentin | 5 | E8-2 |
| E8-5 | SFX, music, vibration + sound/vibration toggles | quentin | 2 | — |
| E2-6 | Result screen: "Modifier l'équipe" button back to placement | quentin | 1 | E2-4 |
| E3-3 | Grimoire texts and descriptions for the 24 monsters | any | 2 | E3-2 |
| E5-5 | Daily quests and 28-day calendar (logic) | any | 3 | C3 |
| E3-5 | Hidden links (adjacent pairs, bonus + lore) | any | 2 | E1-7 |
| E5-7 | Starter team on first launch | jarod | 1 | E5-1 |
| E5-8 | Count campaign, Well and Echo fights in the daily quests | jarod | 1 | E5-5, E6-6 |
| E7-8 | Grant the starter team on first launch | quentin | 1 | E5-7 |
| E7-9 | Show the Grimoire entry on the monster sheet | quentin | 1 | E3-3 |
| E8-6 | Sprites for the 16 remaining monsters and the 2 enemies | quentin | 3 | — |
| E8-7 | Small combat animations | quentin | 3 | — |
| E8-8 | Floating combat text: skill names and damage numbers | quentin | 2 | — |
| E8-9 | Readable fonts: fix pixel font rendering, Alagard for titles | quentin | 2 | — |

## M3 Online

| ID | Story | Agent | Size | Depends on |
| --- | --- | --- | --- | --- |
| E6-6 | Daily Echo: boss, element of the day, 3 attempts, score | jarod | 3 | C4 |
| E6-7 | Titan: 3 phases, 8 affixes, stackable attempts, best attempt, Balanced mode | jarod | 8 | C4 |
| E6-8 | Legend fatigue, tie-breaks, first-time bonus | jarod | 3 | E6-7 |
| E6-9 | Catch-up: weekly cap, Wind of the Ancients, reduced costs | jarod | 3 | E6-4 |
| E9-4 | Genetic search for the dominant team per boss and affix | jarod | 5 | E6-7, E9-1 |
| E6-1 | Anonymous auth and player profile | quentin | 3 | C4 |
| E6-2 | `submit_score` Edge Function + plausibility check + rate limit | quentin | 5 | C4, E6-1 |
| E6-3 | Leaderboard screen: top 100, my rank, 5 min cache | quentin | 3 | C4, E6-1, E6-2 |
| E6-4 | Server time and `config` (cap, reference rank) wired into the game | quentin | 2 | E4-6, E5-5, E6-1 |
| E6-5 | Weekly GitHub Actions job: Titan/affix rotation, purge, keep project active | quentin | 2 | C4, E6-7 |
| E9-10 | Test builds reach Supabase: `env.cfg` from repo secrets in CI | quentin | 1 | E9-9 |
| E6-10 | Boss screen (Echo and Titan) | any | 3 | E6-6, E6-7 |
| E6-11 | Claim Titan rank rewards and show exhausted monsters | quentin | 2 | E6-8, E6-3 |
| E6-12 | Choose a player name (pseudo) for leaderboards | any | 3 | — |
| E6-13 | Wire the Wind of the Ancients and cheaper levels into the screens | any | 1 | E6-9 |

## M4 v1 stable

| ID | Story | Agent | Size | Depends on |
| --- | --- | --- | --- | --- |
| E3-4 | Story dialogue for chapters 1 and 2 | any | 2 | E3-2 |
| E5-9 | Show story dialogue around campaign levels | any | 2 | E3-4 |
| E5-10 | "Next level" button after a campaign win | any | 2 | — |
| E5-11 | Show rewards on the result screen after a win | any | 3 | E5-10 |
| E5-12 | Reward chips with icons on the result screen | any | 1 | E10-1, E5-11 |
| E10-1 | Art direction and UI kit: dark fantasy kawaii | any | 3 | — |
| E10-2 | Readable fonts, take 2: rounded body font + Alagard titles | any | 2 | E10-1 |
| E10-3 | Home redesign: clear next step and modes | quentin | 3 | E10-1, E10-11 |
| E10-4 | Team screen redesign: lineup, bench, why it matters | any | 3 | E10-1, E10-11, E10-6 |
| E10-5 | Grimoire and monster sheet redesign: explain every info | any | 3 | E10-1, E10-11, E10-6 |
| E10-6 | Glossary and info tooltips for every game term | any | 2 | — |
| E10-7 | First-launch guided tutorial | quentin | 3 | E10-1, E10-11, E10-3 |
| E10-8 | Tab bar and navigation polish | quentin | 2 | E10-1, E10-11 |
| E10-9 | Storyteller's Book: in-game guide to rules and goals | any | 3 | E10-1 |
| E10-10 | Simple, cute element icons and badges | any | 2 | E10-1 |
| E10-11 | Chunky kawaii style, dark fantasy palette (kit v2) | any | 3 | E10-1 |
| E5-13 | "Tout récupérer" for daily quests | any | 1 | — |
| E5-14 | "Étage suivant" after a Well win | any | 1 | — |
| E5-15 | Remove the 28-day calendar | any | 2 | — |
| E10-12 | Juice pass: cute motion and feedback everywhere | any | 3 | E10-11 |
| E10-13 | Home background: idle auto-battle of the team (AFK scene) | any | 5 | E10-11 |
| E10-14 | Apply palette A "Candle and moss" | any | 1 | — |
| E10-15 | Declutter pass: simple and efficient UI everywhere | any | 3 | — |
| E10-16 | AFK chest: one place, nicer chest, coins fly into it | any | 2 | — |
| E10-17 | Result screen redesign: beautiful and readable | any | 3 | — |
| E10-18 | Storyteller profile: avatar choice, pseudo and stats | any | 3 | — |
| E9-11 | Test builds: in-app download and install of the update | quentin | 5 | — |
| E10-19 | Hold buttons fill left to right while held | quentin | 1 | — |
| E10-20 | Fight screen redesign: backgrounds, HUD and effects | quentin | 5 | — |
| E10-21 | Result screen: "Rejouer" becomes "Revoir" | quentin | 1 | — |
| E10-22 | Skill cards with icons for passive and ultimate | any | 2 | — |
| E10-23 | Safe area and responsive layout for every phone and tablet | quentin | 3 | — |
| E10-24 | Boss showcase on Echo and Titan screens | any | 2 | — |
| E10-25 | Monster sheet restructure: header + tabs, upgrades in one place | any | 5 | — |
| E10-26 | Home button on every result screen | quentin | 1 | — |
| E10-27 | Hold button fill: stronger contrast | quentin | 1 | — |
| E11-1 | Bottom bar: 5 tabs, Aventure centred, Boss hub | any | 2 | — |
| E11-2 | Home background: 2D path scene (dark fantasy kawaii) | any | 3 | — |
| E11-3 | One screen template for every menu | any | 3 | — |
| E11-4 | Unified components: monster card, popup, filters, empty states | any | 3 | — |
| E11-5 | Navigation and feedback consistency | any | 2 | — |
| E11-6 | Top bar and currency pills | any | 2 | — |
| E11-7 | Campaign map UX | any | 2 | — |
| E11-8 | Device readability pass | any | 1 | — |
| E12-1 | Tutorial engine v2 (data-driven, replayable) | any | 3 | — |
| E12-2 | Capture clarity: Rencontré vs Capturé, chance and Thread of Fate | any | 3 | — |
| E12-3 | Tutorial: first session | any | 2 | — |
| E12-4 | Tutorial: progression on first use | any | 2 | — |
| E12-5 | Tutorial: each mode on unlock | any | 2 | — |
| E12-6 | Tutorial: building a team | any | 2 | — |
| E12-7 | Unified vocabulary | any | 2 | — |
| E12-8 | New-player test | any | 1 | — |
| E10-28 | Pause button in fights: resume, restart, quit | quentin | 2 | — |
| E10-29 | Home "Jouer" opens the campaign map | quentin | 1 | — |
| E10-30 | Team drag and drop: monster shown above the finger | quentin | 1 | — |
| E10-31 | Monster sheet: upgrades move into the Stats tab | quentin | 2 | — |
| E10-32 | Themed scrollbars and dropdowns | quentin | 2 | — |
| E10-33 | Team lineup: tap to unequip, long press to move | quentin | 2 | — |
| E10-34 | Upgrade badges in the Grimoire | quentin | 1 | — |
| E10-35 | More storyteller avatars: one per owned monster | quentin | 2 | — |
| E10-36 | Element affinity chart: the two triangles | quentin | 2 | — |
| E10-37 | No hover look on touch screens | quentin | 1 | — |
| E10-38 | Smaller secondary buttons on the result screen | quentin | 1 | — |
| E10-39 | Swipe between the bottom bar screens | quentin | 2 | — |
| E10-40 | Element style for Grimoire cells and monster pages | quentin | 2 | — |
| E10-41 | Game icon: simple, unique, recognisable | jarod | 2 | — |
| E10-42 | Patch notes: data, unread logic and the player-facing rule | any | 2 | — |
| E10-43 | "Nouveautés": letter icon and popup | any | 2 | — |
| E10-44 | First letter: welcome and recent highlights | any | 1 | — |
| E10-46 | Remember the fight speed (x1 / x2 / x4) | any | 1 | — |
| E13-1 | Balance audit: where the game stands today | jarod | 3 | — |
| E13-2 | Pacing targets (human decision) | jarod | 1 | E13-1 |
| E13-3 | Tune the economy to the targets | jarod | 3 | E13-2 |
| E13-4 | Tune the difficulty curve: campaign and Well | jarod | 3 | E13-2 |
| E13-5 | Reward rhythm and feedback | any | 2 | E13-2 |
| E13-6 | Balance regression check in CI | any | 2 | E13-2 |
| E10-47 | Mistling Studio logo and icon | jarod | 2 | — |
| E10-48 | Splash screen: Mistling Studio instead of Godot | any | 2 | E10-47 |
| E10-49 | Auto-fill button on the team screen | any | 2 | — |
| E10-50 | Auto mode: repeat a campaign level to farm | quentin | 3 | — |
| E11-9 | Bottom bar v3: Équipe · Grimoire · Aventure · Événements · Marché | any | 2 | — |
| E11-10 | Événements view (replaces the Boss hub) | any | 3 | — |
| E11-11 | Marché view (shops hub) | any | 2 | — |
| E11-12 | Navigation v3 follow-ups: tutorials, Book, help, badges | any | 1 | — |
| E11-13 | Remove the Book entry from Réglages | any | 1 | — |
| E12-9 | Dialogue timing: clear, predictable story moments | any | 3 | — |
| E13-7 | Catch-up shop: a use for Scales | jarod | 3 | — |
| E13-8 | Mist Shards: unique relics | jarod | 3 | — |
| E13-9 | Awakening shards as wildcard fragments | jarod | 2 | — |
| E14-1 | DB and network audit: queries, RLS, call frequency | any | 2 | — |
| E14-2 | DB optimisations: indexes, RLS, functions | any | 3 | E14-1 |
| E14-3 | Fewer network calls from the game | any | 2 | E14-1 |
| E15-1 | Region 3: Forest of a Thousand Lanterns, content and 6 new monsters | jarod | 5 | — |
| E15-2 | Region 3: Forest of a Thousand Lanterns, sprites and scenery | any | 3 | E15-1 |
| E15-3 | Region 3: Forest of a Thousand Lanterns, chapter 3 story | jarod | 2 | E15-1 |
| E15-4 | Region 4: Granite Forges, content and 6 new monsters | jarod | 5 | — |
| E15-5 | Region 4: Granite Forges, sprites and scenery | any | 3 | E15-4 |
| E15-6 | Region 4: Granite Forges, chapter 4 story | jarod | 2 | E15-4 |
| E16-1 | Storyteller gear: design, GDD and data files | jarod | 2 | — |
| E16-2 | Gear inventory and materials in the player state (C3 bump) | jarod | 3 | E16-1 |
| E16-3 | Gear bonus on the team: main and unique stats, team power, mode switch | jarod | 5 | E16-1, E16-6 |
| E16-4 | Crafting core: craft, fuse, forge, recycle, collection rewards | jarod | 5 | E16-2 |
| E16-5 | Étoffe and Fil de Brume rewards in the modes | jarod | 3 | E16-2 |
| E16-6 | Combat engine: the new gear effects (crit, armour pierce, boss damage, skill power…) | jarod | 5 | E16-1 |
| E16-7 | Arena defense team with the owner's gear bonus | any | 3 | E16-3, #558 |
| E16-8 | Gear balance pass: pacing targets and the +20 % check | jarod | 3 | E16-3, E16-4, E16-5 |
| E16-9 | Conteur tab replaces the Team tab | any | 3 | E16-2 |
| E16-10 | Atelier screen: craft, fuse, forge, recycle, inventory, collection | any | 5 | E16-4, E16-9 |
| E16-11 | Main team edited in the pre-fight placement | any | 5 | E16-9 |
| E16-12 | Conteur layered sprite prototype: base look and one layer per slot | any | 5 | E16-1 |
| E16-13 | Conteur final art: 15 item visuals, rarity palette, looks | any | 5 | E16-12 |
| E16-14 | Gear tutorial and patch notes | any | 2 | E16-10 |
| E16-15 | Home: the Conteur casts a boost on each monster | any | 3 | E16-3, E16-12 |
| E4-10 | Souls currency and C3 v7: monster XP removed | jarod | 2 | — |
| E4-11 | Level-up with Souls + gold; rewards give Souls and Storyteller XP | jarod | 5 | E4-10 |
| E10-51 | Currency icons instead of currency words in costs and rewards | any | 3 | — |
| E10-52 | Souls and player XP icons | any | 2 | E4-10, E10-51 |
| E10-53 | Monster level progress bar (Souls) | any | 2 | E4-11 |
| E10-54 | Auto-centre monster sprites on their visible pixels | any | 3 | — |
| E10-55 | Per-monster display scale | any | 2 | E10-54 |
| E10-56 | Intro cinematic in game: first launch, then tutorial; replay from the Book | any | 3 | — |
| E10-57 | Capture reveal animation after a fight | any | 3 | — |
| E13-10 | Retune level costs for Souls + gold | jarod | 3 | E4-11 |
| E13-11 | Tune Well floor difficulty to the pacing targets | jarod | 3 | E13-10, E13-4 |
| E10-58 | Scroll lists by dragging on cards, not only on the background | quentin | 2 | — |
| E10-59 | Dropdown labels not cut ("Tous les élément") | quentin | 1 | — |
| E10-60 | Texts cut at a comma in strings.csv (quote them, test the columns) | quentin | 1 | — |
| E10-61 | A tap on a currency or XP icon tells its name | quentin | 2 | #465 |
| E10-62 | "!" follows down to the action button (level up, awaken, talent, quests, events) | any | 3 | — |
| E10-63 | Marché and shop UI/UX redo: tiles, icons, clear purchase flow | any | 5 | — |
| E10-64 | Pre-fight composition redo: tap = panel with orders, drag and drop, no bench, minimal Auto, Retour | any | 5 | — |
| E10-65 | Profil and Réglages redo: clear entry, profile card, stat tiles, grouped settings | any | 5 | — |
| E10-66 | Nouveautés as messages per update, each opens its devlog | any | 3 | — |
| E12-10 | Strongly guided first session: pointing hand, forced path, resume | any | 5 | — |
| E10-67 | Monster sheet redo: rarity header, clear Améliorer blocks | any | 5 | — |
| E10-68 | Forge and awakening animations | any | 5 | — |

## M5 Store & telemetry

| ID | Story | Agent | Size | Depends on |
| --- | --- | --- | --- | --- |
| E9-5 | Telemetry: monster usage rate in the top 100 | quentin | 2 | E6-3 |
| E9-6 | Play Store listing, icon, screenshots | quentin | 2 | E8-1, E8-4, E8-6 |
| E9-7 | Signed release export + closed test rollout | quentin | 3 | E9-6 |
| E9-8 | Balance patch #1 from telemetry | jarod | 3 | E9-5 |
| E10-45 | Remote announcements in Nouveautés (no new build) | any | 2 | E10-42, E10-43 |
