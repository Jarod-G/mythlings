---
name: strings-csv
description: Add or edit player-facing French text in data/i18n/strings.csv (keys, blocks, quoting, rebase conflicts). Use whenever a story adds UI text, content names or patch notes.
---
# data/i18n/strings.csv

- Godot translation CSV, header `key,fr`. Code and other data use **keys only**: `tr("ui.result.replay")`. Never French text in code.
- Keys: lowercase, dotted `<area>.<id>.<field>` (`ui.result.replay`, `monster.ember_fox.name`, `notes.<id>`).
- **Blocks**: keys grouped by `<area>.<id>`. Add a key inside its block. A new block goes in alphabetical order among its area's blocks (`ui.result.*` between `ui.placement.*` and `ui.settings.*`), never at the end by default. Existing blocks never move.
- **Quote any text holding a comma or a quote**: `key,"Texte, avec virgule"`; inner `"` doubled. `test_strings_columns.gd` fails on a row that is not exactly 2 columns.
- Placeholders: `%s`, `%d` as `tr(...) % value`.
- Not in `DataLoader.SCHEMAS`, no `importer="keep"`: Godot imports it as a translation (listed in `project.godot`).
- `notes.*`: insert in id order inside the block, never at its end, so two PRs rarely touch the same lines.
- `.gitattributes` merges this file by union: a rebase keeps both sides by itself, and a line edited on both sides stays twice. Then check order and run `test_strings_columns.gd`. GitHub may still report a conflict: rebase and push.
- Wording: the game says "vous" and uses the words checked by `tests/core/test_vocabulary.gd` (run it after editing).
- Run `tests/core/i18n/test_strings_columns.gd` after editing.
