# Mass simulator (E9-1)

Runs many fights without display, through the core only, and writes one CSV row per fight.
Same spec and same `data/` → the same file, byte for byte.

## Command

From the repo root (after `godot --headless --import` once):

```sh
godot --headless -s res://tools/sim/run_sim.gd -- --spec=tools/sim/example_spec.json --out=build/sim/fights.csv
```

| Parameter | Meaning |
| --- | --- |
| `--spec=<file>` | JSON spec, below. |
| `--out=<file>` | CSV to write, overwritten. Its folder is created; inside the project it gets a `.gdignore` so Godot does not import the CSV as a translation. |

Relative paths start at the repo root. The exit code is `0` on success and `1` on any error (bad
spec, unknown monster, invalid team…); no CSV is left behind after an error. `build/` is ignored
by git. Keep outputs in a subfolder, not at the repo root.

`run_level_rules.gd -- [--search]` checks every level with a rule (#1041): the default placement loses, others win.

## Spec

```json
{
	"seeds": {"first": 1, "count": 1000},
	"matchups": [
		{"name": "foxes", "mode": "tower", "player": [ ... ], "enemy": [ ... ]}
	]
}
```

| Key | Meaning |
| --- | --- |
| `seeds` | `{"first", "count"}` or a list such as `[1, 7, 42]`. A matchup may set its own. |
| `matchups[].name` | Label in the CSV. Default `matchup_<index>`. |
| `matchups[].mode` | `"tower"` (default) or `"boss"`. |
| `matchups[].player`, `.enemy` | Units in the format of contract C1 (`docs/contracts/C1-combat-log.md` §2): `monster_id`, `level`, `row`, `col`, and optionally `source`, `orders`, `stars`, `relics`, `talents`. |

`run_vigil.gd -- [--runs=200] [--level=20]` plays whole Veillée runs (#1039) and prints the share finished and of the wins per power.

Fights run in order: every seed of the first matchup, then of the next. `example_spec.json` holds
two placements of the same team. The seed only breaks exact ties (GDD §5), so many seeds of one
matchup often give the same fight: vary teams and placements to measure balance.

## Columns

| Column | Meaning |
| --- | --- |
| `matchup`, `seed`, `mode` | The fight. |
| `winner`, `reason`, `duration` | From the `end` event; duration in simulated seconds. |
| `score` | Boss mode only. |
| `player_team`, `enemy_team` | `id@level:row.col[order=value]` per unit, joined with `\|`, in uid order. Stars, relics and talents are not repeated here. |
| `p0_damage` … `p4_damage`, `e0_damage` … `e4_damage` | HP and shields each unit removed from others, overkill excluded. `p0` is the first unit of `player_team`. Empty when the side has no such unit. |
