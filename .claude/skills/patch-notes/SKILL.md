---
name: patch-notes
description: Write the patch note line every PR with a player-visible change needs (a file in data/patch_notes/ + notes.* text). Use when delivering a story or bug fix the player can see.
---
# Patch notes

Every PR with a player-visible change adds:
1. One new file `data/patch_notes/<YYYY-MM-DD>_<id>.csv`: header `id,date,kind,text_key`, one row (kind `new` / `improved` / `fixed`; date = today). Beside it, `<same name>.csv.import` holding `[remap]`, a blank line, `importer="keep"` (copy another one).
2. Its French text under `notes.<id>` in `strings.csv`, **inserted in id order inside the `notes.*` block**, not at its end (see the strings-csv skill; quote commas).

## Writing rules (players read this)
- **Vouvoiement** (the game says "vous": `test_vocabulary.gd` fails on tu/ton/ta/tes/toi), plain words, no jargon (no "C3", "auto-fill", "sweep", class names). Game vocabulary: "ligne" not "rangée" (see `test_vocabulary.gd`).
- Say what the player can now do or see, and where. One idea per note, ~25 words max.
- A fix says what was wrong in player terms ("Le coffre ne cache plus le bouton Jouer.").
- Good: "Nouvelle région : la Forêt aux Mille Lanternes, avec six yōkai à capturer." / "Touchez votre nom sur l'Accueil pour changer d'avatar."
- Bad: "Region 3 data and 6 monsters added (E11-2)."

No note for core-only, test, docs or CI work. A reviewer asks for it (non-blocking) when missing.
