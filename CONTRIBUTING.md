# Contribuer à Mythlings

## Branches

On ne pousse jamais directement sur `main`. Chaque travail part d'une branche à jour depuis `main` :

| Préfixe   | Usage                                   | Exemple                    |
|-----------|-----------------------------------------|----------------------------|
| `feat/…`  | nouvelle fonctionnalité / user story    | `feat/combat-tour-par-tour` |
| `fix/…`   | correction de bug                       | `fix/crash-invocation`      |
| `chore/…` | outillage, CI, dépendances, rangement   | `chore/maj-gut`             |

Une PR par user story.

## Commits

On suit [Conventional Commits](https://www.conventionalcommits.org/fr/) :

```
<type>(<portée optionnelle>): <description à l'impératif>
```

Types courants : `feat`, `fix`, `chore`, `test`, `docs`, `refactor`, `perf`, `ci`.

Exemples :

```
feat(combat): ajoute le calcul des dégâts élémentaires
fix(data): corrige le type de la colonne cooldown
test(rng): vérifie la reprise d'une suite depuis un état sauvegardé
```

## Pull requests

1. Lancez les tests en local, ils doivent être verts :
   `godot --headless -s addons/gut/gut_cmdln.gd -gexit`
2. Ouvrez une PR vers `main` en remplissant le template (quoi, pourquoi, comment tester, captures).
3. Il faut **1 review approuvée de l'autre dev** avant de fusionner.
4. Les tests doivent être verts sur la PR.

## Règles de code

- Le combat est déterministe : aucun `randf()` / `randi()` / `shuffle()` / `pick_random()`
  hors de `core/rng.gd`. Passez un `Rng` seedé.
- `core/` ne contient que de la simulation pure (`RefCounted`, aucun nœud, aucune scène).
- Pas de logique de jeu dans `scenes/` ou `ui/` : elles affichent l'état du core.
- Toute valeur d'équilibrage vient de `data/*.csv`.
