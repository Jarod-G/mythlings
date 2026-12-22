extends SceneTree
## Builds the Storyteller gear art from the approved designs (#697), re-runnable:
##   godot --headless -s res://tools/art/build_item_icons.gd
## `item_icons_32.json` -> `assets/sprites/storyteller/icons/<model>.png` (32x32, rarity key colours).
## Items are never drawn on the Conteur (human decision 2026-12-22), so there are no worn layers.

const SOURCE := "res://tools/art/item_icons_32.json"
const DIR := "res://assets/sprites/storyteller"
const KEYS := {"1": "7f007f", "2": "bf00bf", "3": "ff00ff"}
func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "/icons"))
	for model: String in data["maps"]:
		var icon := _icon(data["maps"][model], data["fixed"])
		icon.save_png("%s/icons/%s.png" % [DIR, model])
	print("built ", data["maps"].size(), " items")
	quit()


func _icon(rows: Array, fixed: Dictionary) -> Image:
	var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var cell: String = rows[y][x]
			if cell == ".":
				continue
			image.set_pixel(x, y, Color(KEYS[cell] if KEYS.has(cell) else fixed[cell]))
	return image
