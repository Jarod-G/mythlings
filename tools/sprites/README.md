# Sprite palette tool

Maps every visible pixel of the `monster_<id>_<anim>.png` strips of a folder to the nearest Endesga 32
color. The Mist (`#b55088`) and Light (`#ffffff`) colors are kept for monsters of those elements.

```sh
godot --headless -s res://tools/sprites/run_quantize.gd -- --in=<folder> --out=assets/sprites
```

Then `godot --headless --import` and run the tests: they check every committed strip.
