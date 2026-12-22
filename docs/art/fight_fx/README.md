# Fight effects art

Horizontal strips, transparent, palette A, one dark outline. Copy into `assets/sprites/fx/`, never redraw.
Nearest filter, drawn at 2x (3x on a boss). `preview.png` shows them all.

| File | Frame | Frames | Use |
| --- | --- | --- | --- |
| `fx_<element>_cast.png` | 48x48 | 4, loop, 12 fps | the ultimate on its way; the head points up: flip it to go down. `rock`, `storm`, `frost` fall from above |
| `fx_<element>_impact.png` | 64x64 | 6, once, 0.4 s | on each target. `tide` and `rock` stand on the ground: centre them on the feet, the others on the body |
| `shield_rise.png` | 56x56 | 4, once, 0.25 s | a shield is gained; centred on the monster, in front of it |
| `shield_hold.png` | 56x56 | 1 | outline that stays while the shield lasts: the monster stays readable |
| `shield_block.png` | 56x56 | 4, once, 0.25 s | a hit is absorbed; sparks on top, flip vertically when the hit comes from below |
| `shield_break.png` | 56x56 | 5, once, 0.4 s | the hit empties the shield |

Elements: flame, tide, sylve, rock, storm, frost, light, mist.
