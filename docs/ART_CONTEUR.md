# Art spec: the Conteur and its gear (E16-12)

> Human decision 2026-12-22 (#697): items are **not** drawn on the Conteur. No item layer files are shipped; only base looks use this format. Item art is `icons/<model>.png`.

For the art made by hand (PixelLab for the base, Pixelorama for the item layers). Drawn by
`ui/components/conteur_sprite.gd`.

## Canvas
- **48x48** per frame, like the monsters. Low top-down, low detail. Transparent background, no anti-aliasing.
- **Feet row**: the soles sit on row 44 (rows counted from 0 at the top). **Anchor**: column 24, centred.
- Every layer is drawn on the same canvas and frames as the base, at its final place (never cropped or moved).

## Animations
A strip of 48x48 frames, left to right, one PNG per animation and direction.

| Anim | Frames | Speed | Direction | Needed |
| --- | --- | --- | --- | --- |
| Idle | **1** per base and per item (4 optional later) | 6 fps if 4 | south (front) | now |
| Breathing | none | 2.5 s loop | - | done in code on a 1-frame base (off with reduce motion) |
| Equip bounce | none | - | - | done in code (squash and stretch) |
| Cast (E16-15) | 6 | 10 fps | south | later |

## Files (`assets/sprites/storyteller/`)
- Base look: `base_<look>_south.png` (idle), `base_<look>_cast_south.png`. A look without art shows `default`.
- Story pose: `pose_<pose>.png`, three-quarter view facing **right** (the stage flips it), same canvas and
  feet row: `listen`, `talk`, `surprised`, `think`, `read`, `sad`, `point`, `happy`. The stage picks it:
  their own line `talk`, someone else's `listen`, a two-button choice `think`; a bubble gives the feeling
  of their next line (`alert` surprised, `dots` think, `heart` happy, `drop` sad). `read` and `point` wait
  for a use.
- Gear layer: `<slot>_<model>.png` (idle), `<slot>_<model>_cast.png`. `<slot>` is `hat`, `robe`, `cape`,
  `boots` or `grimoire`; `<model>` is the id in `data/storyteller_gear.csv`, for example `hat_scholar_hat.png`.
- A layer has as many frames as the base idle. An item without a file is simply not drawn.
- Layer order, back to front: cape, base, boots, robe, hat, grimoire (held in the hand on the right).

## Rarity colours
Paint the parts that change with rarity with these three key colours, and nothing else in them:

| Key | Use |
| --- | --- |
| `#7F007F` | dark (shadow) |
| `#BF00BF` | middle |
| `#FF00FF` | light |

The game swaps them for the rarity ramp (common grey, rare blue, epic violet, legendary gold, mythic
crimson). Every other colour stays as painted, so one drawing per model covers the five rarities.
Forge +5 and +10 add a glow around the opaque pixels, and Mythic sparkles: both come from the code.
Keep 1 free pixel around each item so the glow is not cut by the canvas.
