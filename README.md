# Mythlings

Collectionne des créatures mythiques, compose ton équipe et regarde-la se battre seule.
Un jeu mobile Android d'auto-battle en pixel art, jouable d'une main en portrait.
Fais évoluer tes Mythlings, débloque leurs compétences et grimpe d'étage en étage.

Game Design Document : https://claude.ai/artifact/KfkFfp6wz7uPJqnQtfqGRX

## Prérequis

- [Godot 4.7.2](https://godotengine.org/download/archive/) (version standard, pas .NET)
- Git
- Pour les commandes ci-dessous, l'exécutable Godot accessible sous le nom `godot`.
  Sous Windows, utilisez la version `_console.exe` (elle affiche la sortie dans le terminal),
  par exemple via un alias :
  ```powershell
  Set-Alias godot "C:/chemin/vers/Godot_v4.7.2-stable_win64_console.exe"
  ```

Le framework de tests [GUT](https://github.com/bitwes/Gut) 9.7.1 est inclus dans `addons/gut`.

## Lancer le jeu

```sh
godot --path .          # lance le jeu
godot -e --path .       # ouvre l'éditeur
```

Ou ouvrez `project.godot` depuis le gestionnaire de projets de Godot, puis F5.

## Lancer les tests

```sh
godot --headless --import                              # une fois, après un clone
godot --headless -s addons/gut/gut_cmdln.gd -gexit
```

La configuration est dans `.gutconfig.json` (tous les `test_*.gd` sous `tests/`).
Le code de sortie est 0 si tous les tests passent.

## Contribuer

Voir [CONTRIBUTING.md](CONTRIBUTING.md).
