# Visual style guide

The source of truth is the code: `ui_palette.gd` (colors) and `theme_builder.gd` (theme). This page explains
the choices. Preview: run `scenes/style_guide/style_guide.tscn`.

## Palette: Endesga 32

<https://lospec.com/palette-list/endesga-32> (32 colors). Every color in the game comes from it, sprites
included (PixelLab generation, E8-4: use the palette as the color constraint).

### Elements (reserved)

Each element has one color, used **for nothing else**. A color never shows an element on its own: the
element icon (16×16) and the frame shape carry it too (GDD §8).

| Element | French | Color |
| --- | --- | --- |
| `flame` | Flamme | `#e43b44` |
| `tide` | Marée | `#0099db` |
| `sylve` | Sylve | `#63c74d` |
| `rock` | Roche | `#b86f50` |
| `storm` | Orage | `#feae34` |
| `frost` | Givre | `#2ce8f5` |
| `light` | Lumière | `#ffffff` |
| `mist` | Brume | `#b55088` |

Because `#ffffff` is Light's, interface text is `#c0cbdc`, never pure white.

### Interface

| Use | Color |
| --- | --- |
| Background | `#181425` |
| Panel, disabled button | `#262b44` |
| Button, bar background | `#3a4466` |
| Muted | `#5a6988` |
| Secondary text | `#8b9bb4` |
| Text | `#c0cbdc` |
| Main button (one per screen) | `#f77622`, text `#181425` |
| HP bar | `#3e8948` |
| Energy bar | `#e4a672` |
| Danger / defeat | `#a22633` |

Desaturated backgrounds, saturated monsters (GDD §8 figure/ground): backgrounds and panels stay in the dark
blue-greys above.

## Fonts

[Pixelify Sans](https://github.com/eifetx/Pixelify-Sans) (SIL OFL 1.1), `assets/fonts/PixelifySans.ttf`.
Body text. It covers French (accents, `œ`, `« »`). It has no pixel grid that fits the text sizes, so it is
imported with gray antialiasing and light hinting (no subpixel positioning): strokes stay even at every size and
screen scale.

[Alagard](https://www.dafont.com/alagard.font) by Hewett Tsoi (free with credit), `assets/fonts/Alagard.ttf`:
titles, crisp at multiples of 16 px. It has no accents; Pixelify Sans is its fallback.

| Size | Use | Theme type |
| --- | --- | --- |
| 13 px (minimum) | details, captions | `SmallLabel` |
| 16 px | default | `Label`, `Button` |
| 32 px | titles (Alagard) | `TitleLabel` |

The 360×640 viewport maps about 1:1 to dp on a phone, so 13 px ≈ 13 sp.

## Theme

`ui/themes/main_theme.tres`, generated from the 9-slice textures of the
[Kenney Pixel UI Pack](https://kenney.nl/assets/pixel-ui-pack) (CC0), tinted with the palette:

- `Button`, `PrimaryButton` (main action, bottom center), `Panel`, `PanelContainer`;
- `Label`, `SmallLabel`, `TitleLabel`;
- `ProgressBar`, `HpBar`, `EnergyBar`.

Set `theme = main_theme.tres` on the root `Control` of each screen. Touch targets stay ≥ 48×48 px with
≥ 8 px gaps (`custom_minimum_size`), which the theme cannot enforce.

To change it: edit `theme_builder.gd` or `ui_palette.gd`, then regenerate:

```sh
godot --headless -s res://ui/themes/build_theme.gd
```

`tests/ui/test_ui_theme.gd` fails if the `.tres` is out of date.

## Element placeholders (E2-3)

Until the sprites exist, a monster is a `ui/components/monster_placeholder.tscn`: an `ElementBadge`
(frame + icon) above an HP bar and an energy bar. An element is always shown by three things together:
its color, its 16×16 icon (`assets/sprites/icon_element_<element>.png`, contract C2) and its frame shape.

| Element | Frame shape | Icon |
| --- | --- | --- |
| `flame` | triangle | flame |
| `tide` | circle | waves |
| `sylve` | pentagon | leaf |
| `rock` | square | boulder |
| `storm` | diamond | lightning bolt |
| `frost` | hexagon | snowflake |
| `light` | 8-point star | sun |
| `mist` | shield | cloud |

Each icon uses its element color, the outline `#181425` and shades that are not element colors (checked
by `tests/ui/components/test_monster_placeholder.gd`). The bars take `set_hp(hp, max_hp)` and
`set_energy(energy, max_energy)` straight from the combat log (C1) and show the ratio from 0 to 100.

## Pixel art

- Nearest filter: project setting `rendering/textures/canvas_textures/default_texture_filter = Nearest`
  (already set, checked by a test).
- Monsters 48×48 per frame, icons 16×16 (naming in contract C2).
- No scaling by non-integer factors inside the game view.

## Licenses

Every third-party asset is listed in [`assets/LICENSES.md`](../../assets/LICENSES.md).
