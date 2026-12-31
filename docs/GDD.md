# Mythlings — Game Design (spec for agents)

> This English file is the **working spec** for agents, condensed from the full GDD.
> The full GDD, in French, with its diagrams, remains the **reference for design intent**: https://claude.ai/artifact/KfkFfp6wz7uPJqnQtfqGRX
> If they contradict each other, the French GDD wins. An open question = `question:human` label on an issue, never decided alone.
> Player-facing names stay in French in the game: see the glossary at the end.

## 1. Pillars

- No power can be bought. No monetization in V1 (cosmetics at most, later).
- In the end game, knowledge beats stats: "Balanced" ranked modes normalize stats.
- Catch-up possible in 3 to 4 months of regular play, not in a week.
- No blocking energy, no punishing streak, no purchase pop-up.
- 5 to 15 min sessions, portrait, one-handed, offline except score submission.
- Zero server cost: everything runs on the phone; free Supabase only stores profiles, scores and snapshots.

## 2. Loop and modes

Farm (zones, expeditions) → Harvest (captures, fragments, essences) → Grow (level, awakening, relics) → Test yourself (Well, Echo, Titan) → milestones unlock what comes next.

Auto mode (won campaign levels): 15 fights for one touch (`auto_fights_per_touch`), then the run pauses until "Continuer".

| Mode | Session | Frequency | Rewards |
| --- | --- | --- | --- |
| Expeditions (offline) | 10 s | Each time the game opens, 8 h max | XP, gold, essences; uses bench monsters |
| Campaign (farm) | 1 to 3 min | Unlimited | Captures of the zone's monsters, fragments, relics |
| Daily quests | ~10 min | 1/day | Scales, awakening shards |
| Daily Echo (daily boss) | 1 to 2 min | 3 attempts/day | Essences of the element of the day, daily leaderboard |
| Titan of the week (weekly boss) | ~2 min | 3 attempts/day, stackable up to 6 | Leaderboard, unique relics, titles |
| Well of Oblivion (endless tower) | 1 to 3 min/floor | Unlimited | Milestone rewards every 10 floors, leaderboard |
| La Veillée (`vigil`, run with powers) | ~10 min | Unlimited | Gold, Souls, fragments; first finished run of the day pays triple |

Unlocks: campaign and expeditions from the start; quests at Storyteller Rank 3; Well at rank 5; Echo at rank 10; Titan after chapter 1; Balanced modes and seasonal Well after chapter 3; La Veillée after `dunes_10`.

### Campaign
- 6 regions × 20 levels; each level has its own list of capturable monsters.
- Sweep (instant result) of a 3-star level, limited to 30 per day.
- Level rules (`level_rules.csv`, 4 levels per region, one rule each, never a Guardian): **wind** (the player's two rows swap every 10 s), **hidden** (one enemy cannot be targeted for 12 s; an area hit on its cell reveals it), **bridge** (3 monsters only). The enemy level is lowered so that the default placement loses and a good one wins.

### Daily
- Daily reset at 04:00 Europe/Paris (quests, Echo, daily counters). Weekly reset on Monday at 04:00 Europe/Paris (Titan).
- 5 quests drawn from a pool that encourages variety ("win 3 fights with a Sylve").
- Daily Echo: the element changes every day. Kept score = best of the 3 daily attempts (not the sum).

### Titan of the week
- 6 Titans in rotation, one Mist affix per week (pool of at least 8 affixes).
- 3 phases (at 66 % and 33 % HP).
- Kept score = best attempt of the week (not the sum).
- Two leaderboards: Free and Balanced (normalized stats).
- Rewards: guaranteed damage tiers + percentiles (top 1, 5, 10, 25, 50 %).

### Well of Oblivion
- Floors 1 to 100 hand-designed (placement puzzles), then generated from a shared seed.
- Guardian + reward every 10 floors.
- Leaderboard: floor reached, then lowest team power.
- Monthly seasonal Well: modifiers, balanced stats, leaderboard reset.

### Rotating top 100
1. Prestige rewards (title, frame, aura). Resources ≤ top 1 % tier + 20 %. Never exclusive monsters or relics.
2. Legend fatigue: the 5 monsters of the team ranked top 100 are "exhausted" for the next Titan (same rule month to month for the seasonal Well). Only the top 2 damage dealers (#189).
3. Top 100 teams and replays published at reset, not during the week.
4. Titan + rare affix combination (48 combinations minimum).
5. First entry in the top 100: Mist Shards ×2.
6. Tie-break: lowest team power, then fewest attempts.

## 3. World

Mythlings are small spirits born from human stories. Forgotten, they become Hollows (dark versions, corrupted by the Hollow Mist). The player is a Storyteller who records them in their Grimoire. Cute on the surface, melancholic underneath. Light dialogue, dark and poetic Grimoire entries.

| Region | Element | Inspiration |
| --- | --- | --- |
| Amber Dunes | Flame | Egyptian solar myths |
| Deep Archipelago | Tide | Greek sea myths |
| Forest of a Thousand Lanterns | Sylve | Japanese folklore (yōkai) |
| Granite Forges | Rock | Norse myths |
| Howling Peaks | Storm | Slavic myths |
| Silent Tundra | Frost | Far North myths |

6 chapters, each ending with the region's Titan. Twist: the Mist is a Mythling, Lethe, the myth of oblivion. The Well is a descent into the Mist. Echoes are fragments of Titans.

## 4. Monsters

Each monster: Element + Lineage + Role + passive + ultimate. Team of 5. Rarity only changes how hard it is to obtain: same power budget at max level.

### Elements
- Primal triangle: Flame > Sylve > Tide > Flame.
- Celestial triangle: Rock > Storm > Frost > Rock.
- Light and Mist fight each other, neutral against everything else. Hollow versions (corrupted monsters, V2) are Mist; monsters of the Hollow lineage keep their own element.
- Advantage +25 % damage dealt, disadvantage −20 %, neutral between triangles.

### Lineages (bonuses at 2 and 4)
| Lineage | Bonus at 2 | Bonus at 4 |
| --- | --- | --- |
| Totem Beasts | +8 % attack per living Beast | Beasts hit the same target together |
| Colossi | Shield of 15 % HP at start | Shield recharged at mid-fight |
| Wandering Spirits | First hit taken is cancelled | Also dodges the first crowd control |
| Sylphs | Heals +20 % | Overheal → shields |
| Dracs | +30 energy at start | Next ultimate costs −25 % |
| Hollows | 10 % lifesteal | Each Hollow weakens enemy heals |

### Roles
Guardian (front, tanks, taunts) · Blade (front, melee) · Arcanist (back, ranged, line/column/cross areas) · Support (back, heals, shields) · Binder (back, stuns, slows, drains energy) · Stalker (jumps onto the back row).

### Hidden links
Pairs from the same myth adjacent on the grid: small bonus + shared lore. Not listed in game.

### Content
MVP 24 monsters (4 per element); launch 36 + Hollow versions; then 4 to 6 per month.

## 5. Combat (auto-battle + placement)

- Deterministic: same input → same result. No random crits or dodges. The seed only breaks exact ties.
- Grid of 2 rows × 3 columns per side, 5 monsters, one empty cell.
- Melee: hits the front enemy in the same column, otherwise the closest. The back row is protected while someone stands in front (except Stalkers and some areas).
- Area shapes: line, column, cross, adjacent.
- Speed → action gauge. Basic attack +25 energy, hit taken +10. At 100, automatic ultimate.
- Max duration 60 simulated s: defeat (tower) or end of scoring (boss).
- Playback x1, x2, x3, "skip to result" button for an already won fight.
- Pre-combat orders per monster: target priority (closest, weakest, back row, enemy Support) and ultimate timing (as soon as possible, or trigger: boss < 50 %, ally < 30 %).
- The core produces a **combat log** (list of events); the display only replays it.

## 6. Progression and economy

| Source | Range | How | Cap |
| --- | --- | --- | --- |
| Level | 1 to 60 | Souls (shared pool) + gold | Storyteller Rank and level cap (§ Catch-up) |
| Awakening | 0 to 5 stars | The monster's fragments | 5 stars |
| Relics | 2 slots, +0 to +10 | Forged, chosen stats (no randomness) | +10 |
| Talents | 3 tiers | 1 choice out of 3 (alternatives, not bonuses) | — |

| Currency | Source | Use |
| --- | --- | --- |
| Gold | Everywhere | Levels, forge |
| Souls (shared pool) | Fights, expeditions | Levels (monsters hold no XP) |
| Essences (one per element) | Echo, expeditions | Awakening, talents |
| Fragments (per monster) | All fights, duplicates | XP and awakening (not capture) |
| Scales | Quests, Titan | Catch-up shop |
| Mist Shards | Titan, Well | Unique relics, Hollows |
| Cloth (Étoffe) | Campaign, expeditions, sweeps | Gear: craft, forge |
| Mist Thread (Fil de Brume) | Well, Titan, Arena, Echo | Gear: craft, recycle value |

### Storyteller gear

The Storyteller is a character dressed with **crafted gear** that boosts the whole fight team. Monsters stay the main source of power; gear is strong but secondary (about +20 % team power fully maxed). Gear is crafted, never dropped, and has no randomness. Data: `storyteller_gear.csv`, `gear_rarities.csv`, `gear_slots.csv`, `gear_forge.csv`, `gear_recipes.csv`, `gear_recycle.csv`, `gear_collection.csv`.

- **5 slots, 15 models** (3 per slot), 5 rarities = 75 items. Each model has its **own effect**, from Common up (the big number, said by a sentence), and a **main stat** of its own (the small one). The three models of a slot share neither. Two worn items with the same main stat add up.

| Model | Slot | Main stat | Own effect |
| --- | --- | --- | --- |
| scholar_hat | Hat | Skill power | crit chance |
| duelist_hat | Hat | Attack | armour pierce |
| hunter_hat | Hat | Speed | boss damage |
| healer_robe | Robe | Skill power | heal received |
| watcher_robe | Robe | Defence | start shield |
| moss_robe | Robe | HP | regeneration |
| wind_cape | Cape | Speed | dodge |
| pilgrim_cape | Cape | HP | status resistance |
| fog_cape | Cape | Defence | area damage reduction |
| spark_boots | Boots | Skill power | start energy |
| courier_boots | Boots | Speed | faster first turn |
| dancer_boots | Boots | Attack | counter-attack chance |
| chant_book | Grimoire | Speed | energy per hit |
| long_tale_book | Grimoire | HP | effect duration |
| chosen_book | Grimoire | Attack | damage of the team's main element |

- **Numbers** (#991, data): own effect 4 / 6 / 8 / 11 / 14 % (Common to Mythic; start energy is flat: 6 / 9 / 12 / 16 / 20; regeneration is half, boss damage double). Main stat at +0 is 0.5 / 1 / 1.5 / 2 / 2.5 % times the stat scale (Attack and Speed 0.5), +0.2 % per forge level (+10 max). Forge milestones at +5 and +10 add a small bonus (0.5 % and 1 %) and make the Storyteller glow. A fully maxed set is about +20 % team power, and the sets of one rarity stay within 3 points of each other; every craft or fusion must be visible.
- **Screens** (#991): an item is always shown by its picture, name, sentence with its number and smaller main stat; before crafting or wearing, "Porté" against "Nouveau" (gain green, loss red) and "Idéal pour"; the Conteur tab lists the worn sentences ("Vos effets"). No abbreviated stat.
- **Craft** a Common item at the Atelier: gold, Cloth and Mist Thread, fixed recipe per model. **Fuse** 3 identical items (same model and rarity) into 1 of the next rarity: it keeps the highest forge level, the other forge levels are refunded in gold. **Forge** +0 to +10: gold and Cloth, cost rising per level. **Recycle** a surplus item into materials (less than its cost). Items stack by (model, rarity, forge level); "Fusionner tout" fuses every full stack. **Collection**: the first craft or fusion of each of the 75 items gives a one-time reward (`gear_collection.csv`: materials, a Storyteller look).
- **Pacing** (45 min/day): first Rare in the first session, first Epic in week 1, first Legendary around month 1, first Mythic in month 2 to 3, full Mythic +10 late game (3 to 4 months, catch-up pillar).
- **Modes**: Campaign, Well, Titan, Echo and Arena apply the bonus (Arena defense is its own team, set in the Arena screen, with the owner's bonus at upload time). Balanced modes: bonus off ("knowledge beats stats").
- **Look**: 4 to 6 base looks chosen by the player; each worn item shows on the character (one layer per slot), rarity changes the palette, Mythic sparkles. A new **Conteur** tab replaces **Équipe**; the main team is edited in the pre-fight placement.
- **Engine effects**: already there: `heal_bonus`, `start_shield`, `start_energy`, `lifesteal`. New (E16-6): `crit_chance`, `armor_pierce`, `boss_damage`, `regeneration`, `dodge`, `status_resist`, `area_reduction`, `first_turn_speed`, `counter_chance`, `energy_per_hit`, `effect_duration`, `main_element_damage`, and `skill_power` (main stat of the Grimoire).

### Fishing (#967, #994)
A few casts a game day. Strike when the float goes under (the reaction time gives perfect / good / common), then keep the marker in the zone by tapping: it falls by itself, a tap pushes it up. In the zone the catch gauge fills, out of it it drains; full = caught, empty = the fish escapes and the cast is lost. Rarer fish: smaller, faster zone and longer to hold; the fishing level widens the zone up to +30 %. A fish is paid only once landed. Data: `side_fishing*.csv`, `economy.csv` `fishing_bar_*`.

### Capture
| Rarity | Chance per win | Average | Guaranteed at |
| --- | --- | --- | --- |
| Common | 10 % | 10 fights | 30 |
| Rare | 4 % | 25 | 75 |
| Epic | 1.5 % | ~67 | 200 |
| Legendary | 0.5 % | 200 | 600 |

- Legendaries only on Guardian levels and Guardian floors of the Well.
- Thread of Fate: visible counter per monster, capture guaranteed at 3× the average.
- Duplicate → fragments of that monster. Wind of the Ancients does not increase captures.

### Diminishing returns (open question)
After ~90 min of farming per day: gains at 50 %, then 25 % after 3 h, never 0. Dailies are never reduced.

### Catch-up
1. Level cap: the higher of the weekly cap (30 at launch, +2 per week) and 30 + 5 per region Titan beaten in the campaign, at most 60; monsters also stop at 10 + Storyteller Rank.
2. Wind of the Ancients (XP and gold) based on the gap to the reference rank (median of active players): >20 ranks ×2.5; 10–20 ×1.75; 5–10 ×1.25; <5 nothing.
3. Levels 20 or more ranks below the cap: −30 % cost.
4. Event monsters capturable later in a permanent zone.
5. Balanced modes from chapter 3.

Targets: ~95 % of max power in ~3 months (1 h 30/day), 4–5 months (45 min/day), 7–8 months (20 min/day).

## 7. Balancing

```
Budget = HP/10 + ATK + 1.5 × DEF + 2 × SPD + Kit value = 1000 ± 3 %
XP(n) = 100 × 1.12^n
```

- Data in `data/*.csv`, never hard-coded.
- Headless simulator: win rate, impact (with/without), boss damage. Outside [45 %, 55 %] → to rework.
- Genetic search for the dominant team per boss/affix.
- Telemetry: alert if a monster is in > 40 % of the Balanced top 100.
- Monthly patch, more buffs than nerfs, full refund 2 weeks after a change.
- Every strategy has a counter; full immunities reserved for affixes; no single bonus > +30 %.

## 8. UI/UX

### Gestalt
- Similarity: one element = one color + one icon + one frame shape, everywhere, and those colors are used for nothing else.
- Proximity: active synergies next to the grid; stats right next to the portrait.
- Common region: one card per mode on the home screen; front/back rows on two distinct bands.
- Closure: grey silhouettes for monsters not yet obtained; segmented synergy bars (2/4).
- Continuity: Well = continuous vertical path; types shown as arrowed circles.
- Common fate: monsters of an active synergy pulse together; hidden link = glowing thread.
- Figure/ground: saturated monsters on desaturated backgrounds; windows on a dimmed background.
- Prägnanz: one main piece of info and one main button per screen; rounded numbers (12.4k).

### Mobile
1. Fat finger: targets ≥ 48 × 48 dp, spaced ≥ 8 dp; drag & drop with the monster shown above the finger and snapped to the cell; tap-tap alternative; undo; long press for irreversible actions.
2. Small screen: one main piece of info, details on long press, icons rather than text, font ≥ 12 sp.
3. One hand: navigation bar at the bottom (5 tabs max: Home, Team, Grimoire, Well, Boss), main button at the bottom center, nothing important at the top.
4. Interruptions: save after every action, recomputable fights, playable without sound (visuals + vibration), notifications on request.
5. Resources: offline first, score upload queue, 30 fps menus / 60 fps combat, APK < 100 MB.
- Accessibility: never color alone.

## 9. Technical

- Godot 4 (GDScript), Android first, portrait 360×640, 48×48 pixel art (16×16 icons), Nearest filter.
- `core/`: pure simulation (RefCounted, no nodes), only randomness source `core/rng.gd`.
- Encrypted local save (`FileAccess.open_encrypted_with_pass`). Offline gains computed with server time.
- Supabase Free: anonymous auth (Google later), RLS, tables `players`, `team_snapshots`, `scores`, `config`. Scores written only through the `submit_score` Edge Function (V1: plausibility; V2: TypeScript re-simulation with reference fights). Weekly GitHub Actions job: Titan/affix rotation, cap, reference rank, purge of daily scores > 30 days.
- Supabase calls over REST via `HTTPRequest`, no addon.

## 10. Roadmap

1. Combat prototype — exit: a fight is fun to watch at x1, and changing a placement changes the result.
2. Solo MVP (24 monsters, 2 regions, expeditions, Well 1–50, dailies, save, simulator) — exit: 5 friends play for a week and come back on their own.
3. Online (auth, Well/Echo/Titan leaderboards, plausibility) — exit: one Titan week without an aberrant score.
4. Google Play closed test (12 testers, 14 days) — exit: no monster > 55 % win rate.
5. Launch (6 regions, 36 monsters, catch-up).
6. V2 (Hollows, Balanced modes, seasonal Well, server re-simulation, cloud save, maybe async PvP arena).

## Glossary (working term → French in-game name)

Player-facing text stays in French. Use these names in data files and UI.

| English | French | English | French |
| --- | --- | --- | --- |
| Storyteller | Conteur | Storyteller Rank | Rang de Conteur |
| Cloth | Étoffe | Mist Thread | Fil de Brume |
| Workshop (crafting) | Atelier | Fuse all | Fusionner tout |
| Hat, Robe, Cape | Chapeau, Robe, Cape | Boots, Grimoire (gear slot) | Bottes, Grimoire |
| Common, Rare, Epic | Commun, Rare, Épique | Legendary, Mythic | Légendaire, Mythique |
| Grimoire | Grimoire | Hollows / Hollow Mist | Creux / Brume Creuse |
| Well of Oblivion | Puits de l'Oubli | Daily Echo | Écho du jour |
| Titan of the week | Titan de la semaine | Thread of Fate | Fil du destin |
| Wind of the Ancients | Vent des Anciens | Legend fatigue | Usure des légendes |
| Gold | Or | Essences | Essences |
| Fragments (per monster) | Fragments | Scales | Écailles |
| Mist Shards | Éclats de Brume | Awakening shards | Éclats d'éveil |
| Free / Balanced | Libre / Équilibré | Lethe | Léthé |
| Flame, Tide, Sylve | Flamme, Marée, Sylve | Rock, Storm, Frost | Roche, Orage, Givre |
| Light, Mist | Lumière, Brume | Totem Beasts | Bêtes Totems |
| Colossi | Colosses | Wandering Spirits | Esprits Errants |
| Sylphs | Sylphes | Dracs | Dracs |
| Guardian, Blade, Arcanist | Gardien, Lame, Arcaniste | Support, Binder, Stalker | Soutien, Entraveur, Traqueur |
| Amber Dunes | Les Dunes d'Ambre | Deep Archipelago | L'Archipel Profond |
| Forest of a Thousand Lanterns | La Forêt des Mille Lanternes | Granite Forges | Les Forges de Granit |
| Howling Peaks | Les Pics Hurlants | Silent Tundra | La Toundra Muette |
