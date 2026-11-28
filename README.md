# Mythlings

Collect mythical creatures, build your team and watch it fight on its own.
An Android pixel-art auto-battle game, playable one-handed in portrait.
Level up your Mythlings, unlock their skills and climb floor after floor.

Game Design Document (French): https://claude.ai/artifact/KfkFfp6wz7uPJqnQtfqGRX

## Requirements

- [Godot 4.7.2](https://godotengine.org/download/archive/) (standard build, not .NET)
- Git
- For the commands below, the Godot executable available as `godot`.
  On Windows, use the `_console.exe` build (it prints output to the terminal),
  for example through an alias:
  ```powershell
  Set-Alias godot "C:/path/to/Godot_v4.7.2-stable_win64_console.exe"
  ```

The [GUT](https://github.com/bitwes/Gut) 9.7.1 test framework is bundled in `addons/gut`.

## Run the game

```sh
godot --path .          # runs the game
godot -e --path .       # opens the editor
```

Or open `project.godot` from the Godot project manager, then press F5.

## Run the tests

```sh
godot --headless --import                              # once, after a clone
godot --headless -s addons/gut/gut_cmdln.gd -gexit
```

Configuration lives in `.gutconfig.json` (every `test_*.gd` under `tests/`).
The exit code is 0 when all tests pass.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
