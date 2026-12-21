extends SceneTree
## Builds the Storyteller gear art from the approved designs (#697), re-runnable:
##   godot --headless -s res://tools/art/build_item_icons.gd
## `item_icons_32.json` -> `assets/sprites/storyteller/icons/<model>.png` (32x32, rarity key colours)
## and the worn layers `<slot>_<model>.png` (48x48): the icon shrunk to the slot's box on the default
## Conteur (`base_default_south.png`) and placed on it. Majority colour per cell, so no new colours.

const SOURCE := "res://tools/art/item_icons_32.json"
const DIR := "res://assets/sprites/storyteller"
const KEYS := {"1": "7f007f", "2": "bf00bf", "3": "ff00ff"}
## Slot -> [centre x, centre y, max width, max height] on the 48x48 canvas.
const BOX := {
	"hat": [24, 9, 22, 12],
	"robe": [24, 31, 18, 18],
	"cape": [24, 29, 34, 30],
	"boots": [24, 41, 20, 7],
	"grimoire": [39, 31, 11, 13],
}
const COVERAGE := 0.4


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	var slots := _slots()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "/icons"))
	for model: String in data["maps"]:
		var icon := _icon(data["maps"][model], data["fixed"])
		icon.save_png("%s/icons/%s.png" % [DIR, model])
		var slot: String = slots[model]
		_layer(icon, slot).save_png("%s/%s_%s.png" % [DIR, slot, model])
	print("built ", data["maps"].size(), " items")
	quit()


func _slots() -> Dictionary:
	var result := {}
	var lines := FileAccess.get_file_as_string("res://data/storyteller_gear.csv").split("\n")
	for line in lines.slice(1):
		var cells := line.split(",")
		if cells.size() > 1:
			result[cells[0]] = cells[1]
	return result


func _icon(rows: Array, fixed: Dictionary) -> Image:
	var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var cell: String = rows[y][x]
			if cell == ".":
				continue
			image.set_pixel(x, y, Color(KEYS[cell] if KEYS.has(cell) else fixed[cell]))
	return image


func _layer(icon: Image, slot: String) -> Image:
	var used := icon.get_used_rect()
	var box: Array = BOX[slot]
	var factor := minf(float(box[2]) / used.size.x, float(box[3]) / used.size.y)
	var width := maxi(1, roundi(used.size.x * factor))
	var height := maxi(1, roundi(used.size.y * factor))
	var layer := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	var left: int = box[0] - width / 2
	var top: int = box[1] - height / 2
	for ty in height:
		for tx in width:
			var pixel := _cell(icon, used, tx, ty, width, height)
			if pixel.a > 0.0:
				layer.set_pixel(left + tx, top + ty, pixel)
	return layer


## Most common colour of the source cell, transparent when too little of it is painted.
func _cell(icon: Image, used: Rect2i, tx: int, ty: int, width: int, height: int) -> Color:
	var x0 := used.position.x + tx * used.size.x / width
	var x1 := maxi(x0 + 1, used.position.x + (tx + 1) * used.size.x / width)
	var y0 := used.position.y + ty * used.size.y / height
	var y1 := maxi(y0 + 1, used.position.y + (ty + 1) * used.size.y / height)
	var counts := {}
	var painted := 0
	for y in range(y0, y1):
		for x in range(x0, x1):
			var c := icon.get_pixel(x, y)
			if c.a > 0.5:
				painted += 1
				counts[c] = counts.get(c, 0) + 1
	if painted < COVERAGE * (x1 - x0) * (y1 - y0):
		return Color(0, 0, 0, 0)
	var best := Color(0, 0, 0, 0)
	var top := 0
	for c: Color in counts:
		if counts[c] > top:
			top = counts[c]
			best = c
	return best
