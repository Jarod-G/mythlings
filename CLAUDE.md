# CLAUDE.md — Mythlings

## Pitch

Mythlings est un jeu mobile Android de collection de monstres en auto-battle : le joueur
collectionne des créatures mythiques, compose son équipe, et les combats se déroulent seuls.
Godot 4.7.2 (GDScript), pixel art, écran portrait 360x640, renderer Mobile.

GDD complet (fait foi en cas de contradiction) : https://claude.ai/artifact/KfkFfp6wz7uPJqnQtfqGRX

## Documents de référence

À lire avant toute story :

- [`docs/GDD.md`](docs/GDD.md) : game design condensé pour les agents (chiffres, règles).
  Une décision de design qu'il ne couvre pas → `question:humain`, jamais tranchée seul.
- [`docs/AGENTS.md`](docs/AGENTS.md) : protocole de travail à deux agents (GitHub comme seul
  canal, labels, cycle de session `/next`, règles).
- [`docs/EPICS.md`](docs/EPICS.md) : epics, user stories et répartition des points par milestone.
- [`docs/contracts/`](docs/contracts/) : contrats d'interface entre les domaines des deux agents.
  Un contrat approuvé est gelé ; on code contre lui, on ne le contourne pas.

Commandes d'agent (`.claude/commands/`, copies de `docs/agent-commands/`) :
`/next` (session de travail), `/review` (relecture d'une PR), `/plan-backlog` (création du
backlog GitHub, une seule fois, par l'agent de Jarod).

## Arborescence et ce que chaque dossier a le droit de contenir

| Dossier    | Contenu autorisé |
|------------|------------------|
| `core/`    | Simulation pure : combat, économie, RNG seedé, chargement des données. Uniquement des classes `RefCounted`. **Aucun nœud, aucune scène, aucun `preload` de `.tscn`, aucune dépendance à `scenes/` ou `ui/`.** |
| `data/`    | CSV source de vérité : `monsters.csv`, `skills.csv`, `enemies.csv`, `economy.csv`. Chaque CSV a un `.csv.import` avec `importer="keep"` (sinon Godot l'importe comme traduction). Toute colonne doit être déclarée dans `DataLoader.SCHEMAS`. |
| `scenes/`  | Scènes Godot et leurs scripts, pour l'affichage uniquement : elles lisent l'état du core et l'animent. |
| `ui/`      | Thèmes (`ui/themes/`) et composants d'UI réutilisables (`ui/components/`). |
| `assets/`  | `sprites/`, `audio/`, `fonts/`. Pas de code. |
| `tests/`   | Tests GUT (`test_*.gd`, `extends GutTest`), miroir de l'arborescence testée (`tests/core/…`). Données de test dans `tests/fixtures/`. |
| `server/`  | Réservé au backend Supabase (vide pour l'instant). |
| `docs/`    | Documentation : GDD, protocole des agents, epics, contrats (`docs/contracts/`), sources des commandes d'agent (`docs/agent-commands/`). |
| `.claude/` | Commandes Claude Code partagées (`.claude/commands/`). |
| `.github/` | Templates de PR / d'issue et workflows CI. |
| `addons/`  | Plugins tiers (GUT 9.7.1). Ne pas modifier. |

## Règles

- **Combat déterministe** : aucun `randf()`, `randi()`, `randi_range()`, `randf_range()`,
  `Array.shuffle()` ni `Array.pick_random()` hors de `core/rng.gd`. Tout aléatoire passe par
  une instance `Rng` seedée (`Rng.new(seed)`, puis `int_range`, `next_float`, `chance`,
  `pick`, `pick_weighted_index`, `shuffle`). Même seed + mêmes entrées = même combat.
- **Pas de logique de jeu dans `scenes/` ou `ui/`** : règles, calculs et états vivent dans `core/`.
- **Toute valeur d'équilibrage vient des CSV** de `data/` (stats, coûts, taux, cooldowns…),
  chargés par `DataLoader`. Aucun nombre magique d'équilibrage dans le code.
- **Lancer les tests avant chaque commit** ; ne pas committer si un test est rouge.
- **Une PR par user story**, vers `main`, avec 1 review de l'autre dev (voir `CONTRIBUTING.md`).
- Le code nouveau du core est accompagné de tests GUT.

## Commandes

Tests (headless, depuis la racine) :

```sh
godot --headless --import                              # une fois après un clone, enregistre les class_name
godot --headless -s addons/gut/gut_cmdln.gd -gexit
```

Sous Windows, `godot` désigne `Godot_v4.7.2-stable_win64_console.exe` (sur le poste de
Jarod : `C:/Users/ginja/Desktop/godot/Godot_v4.7.2-stable_win64_console.exe`).

### Lancer le projet via le MCP godot

Le serveur MCP `godot` ([godot-mcp](https://github.com/Coding-Solo/godot-mcp)) est déclaré
dans `.mcp.json` et lit l'exécutable dans la variable d'environnement `GODOT_PATH`.

- `GODOT_PATH` doit pointer vers l'exécutable `_console.exe` **avec des slashs** (`C:/…`) :
  le serveur supprime les antislashs des chemins.
- Pour vérifier que le projet démarre sans erreur :
  1. `run_project` avec `projectPath` = racine du dépôt, **en slashs**
     (ex. `C:/Users/ginja/Documents/mythlings`) ;
  2. attendre quelques secondes, puis `get_debug_output` : `errors` doit être vide ;
  3. `stop_project`.
- Après une modification de `.mcp.json` ou de `GODOT_PATH`, redémarrer Claude Code.

## Équipe

- **Dev1 — Jarod** : core, gameplay, données.
- **Dev2 — Quentin** : CI, Android, Supabase, scènes et UI.

Domaines des agents (repris de [`docs/AGENTS.md`](docs/AGENTS.md), qui fait foi) :

| Agent | Dev | Login GitHub | Domaine principal |
| --- | --- | --- | --- |
| `jarod` | Jarod | `Jarod-G` | `core/` (sauf `core/net/`, `core/save/`, `core/offline/`), `data/`, tests du core |
| `quentin` | Quentin | `QuentinKouz` | `scenes/`, `ui/`, `assets/`, `core/net/`, `core/save/`, `core/offline/`, `tools/sim/`, `server/`, `.github/` |

Un agent trouve son identité avec `gh api user --jq .login`. Il ne modifie pas le domaine de
l'autre. Les dossiers partagés (`docs/`, `CLAUDE.md`, `project.godot`) ne changent que dans
une story qui le prévoit explicitement.

## Commits

- Conventional Commits (`feat:`, `fix:`, `chore:`, `test:`, `docs:`, `refactor:`, `ci:`…), en français.
- Les commits de Jarod se terminent par la ligne :
  ```
  Co-authored-by: QuentinKouz <quentinvegeto@gmail.com>
  ```
  C'est la seule ligne de co-auteur : ne pas ajouter de ligne `Co-Authored-By: Claude`.
