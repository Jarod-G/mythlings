# Sprites

## Adding a monster's sprites

1. Export one PNG per animation, named per contract C2:
   `assets/sprites/monster_<id>_<anim>.png`, where `<id>` is the monster's (or enemy's) id in the data files
   and `<anim>` is one of `idle`, `attack`, `cast`, `hit`, `ko`.
2. Each PNG is a **horizontal strip of 48 × 48 px frames**, no spacing, no margin, transparent background.
   Frame count = width / 48 (e.g. 192 × 48 = 4 frames). Colors from the Endesga 32 palette
   (`ui/themes/README.md`).
3. Drop the files in this folder. That's all: Godot imports the PNGs on its own (Nearest filter is the
   project default), and `MonsterSprites` (`ui/components/monster_sprites.gd`) builds the `SpriteFrames`
   at runtime. There's no `.tres` to create and no editor step.

Downloaded or generated sprites go through `tools/sprites/` first, which brings them to the palette.
Over a sprite, combat and placement draw the element icon in the bottom left corner.

## What the game does with them

| Animation | When (combat log, C1) | Loops |
| --- | --- | --- |
| `idle` | standing | yes |
| `attack` | `action` | no |
| `cast` | `ultimate` | no |
| `hit` | `damage` | no |
| `ko` | `death` | no, holds the last frame |

- Playback at 8 frames per second (`MonsterSprites.FPS`).
- `idle` is required: without it, the monster is shown as its element placeholder (frame + icon, E2-3).
  This is not an error.
- Any other missing animation falls back to `idle`.
- A strip whose height isn't 48 or whose width isn't a multiple of 48 is skipped, with a warning in the
  output.

## Other files

- `icon_element_<element>.png`: 16 × 16 element icons (C2), one per element, with `_24` and `_32` versions; drawn by `tools/icons/build_icons.gd`.
- `ui/`: Kenney Pixel UI Pack 9-slices used by the theme (see `assets/LICENSES.md`).
- `storyteller/outfits/<outfit>_<anim>.png`: the Conteur, strips of 8 frames of 64 × 64 px, feet on row 61, axis on column 32,
  facing right. `night` (default) has `idle`, `walk`, `talk`, `joy`, `write`; the seven others have `idle` and `joy`.
  About 7 frames a second; `joy` plays once.
- `tailor/`: the weaver and the furniture of her shop.
