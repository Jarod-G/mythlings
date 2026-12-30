# Fight effects art

Horizontal strips, transparent, one dark outline. The `fx_` strips are ElevenLabs sheets reduced to 20 colours each (Jarod, 30/12). Copy into `assets/sprites/fx/`, never redraw.
Nearest filter, drawn at 2x (3x on a boss). `preview.png` shows them all.

| File | Frame | Frames | Use |
| --- | --- | --- | --- |
| `fx_<element>_charge.png` | 52x52 | 6, once, 0.5 s | behind the monsters: gathers around the caster, then around each friend the ultimate helps |
| `fx_<element>_cast.png` | 44x44 | 6, loop, 12 fps | the ultimate on its way; the head points up: flip it to go down. `rock`, `frost` fall from above; `storm` strikes on the spot, never flipped |
| `fx_<element>_impact.png` | 56x56 | 6, once, 0.4 s | on each enemy target. `tide`, `rock` and `sylve` stand on the ground, their foot on the last row |
| `fx_hit.png`, `fx_heal.png`, `fx_ko.png` | 44x44 | 6, once | a basic hit, a heal, a KO |
| `shield_rise.png` | 56x56 | 4, once, 0.25 s | a shield is gained; centred on the monster, in front of it |
| `shield_hold.png` | 56x56 | 1 | outline that stays while the shield lasts: the monster stays readable |
| `shield_block.png` | 56x56 | 4, once, 0.25 s | a hit is absorbed; sparks on top, flip vertically when the hit comes from below |
| `shield_break.png` | 56x56 | 5, once, 0.4 s | the hit empties the shield |

Elements: flame, tide, sylve, rock, storm, frost, light, mist.
