extends SceneTree
## Builds assets/sprites/ui/kit/ from the interface kit of docs/art/ui_kit (#848), its buttons and
## tabs from the light set (#931): the wood nine-slices at twice their size (nearest, so that every window scale stays crisp), the switch,
## the bars and the icons of the bottom bar.
## godot --headless -s res://tools/art/build_ui_kit.gd

const SOURCE := "res://docs/art/ui_kit/%s"
const OUTPUT := "res://assets/sprites/ui/kit/%s.png"
const BUTTONS: Array[String] = ["button_primary", "button_primary_pressed", "button_secondary",
		"button_secondary_pressed", "button_danger", "button_danger_pressed", "button_disabled",
		"tab", "tab_selected"]
const BOXES: Array[String] = ["panel", "card", "slot"]
## The labels of the camp, in wood only.
const CAMP: Array[String] = ["button_label", "button_label_pressed"]
## The other materials of the kit, saved as `<material>_<box>`.
const MATERIALS: Array[String] = ["parchment", "stone"]
const NAV: Array[String] = ["adventure", "events", "grimoire", "shop", "storyteller"]
const MARGIN := 10
const SWITCH := Vector2i(56, 32)
const KNOB := Vector2i(28, 32)
const BARS := {"bar_back": Color("24170f"), "bar_hp": UiPalette.HP,
		"bar_energy": UiPalette.ENERGY, "bar_ready": UiPalette.GOLD,
		"bar_amber": UiPalette.PRIMARY}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT.get_base_dir())
	for box in BUTTONS + BOXES:
		var folder := "light/" if box in BUTTONS else ""
		_double("%swood/%s.png" % [folder, box], box)
		for material in MATERIALS:
			_double("%s%s/%s.png" % [folder, material, box], "%s_%s" % [material, box])
	for box in CAMP:
		_double("light/wood/%s.png" % box, box)
	for icon in NAV:
		_read("nav_%s_32.png" % icon).save_png(OUTPUT % ("nav_%s" % icon))
	for state: Array in [["on", "button_primary", SWITCH.x - KNOB.x], ["off", "button_label", 0]]:
		var switch := _nine(_read("wood/slot.png"), SWITCH)
		var knob := _nine(_read("light/wood/%s.png" % state[1]), KNOB)
		switch.blend_rect(knob, Rect2i(Vector2i.ZERO, KNOB), Vector2i(state[2], 0))
		switch.save_png(OUTPUT % ("switch_%s" % state[0]))
	_read("light/wood/button_primary.png").save_png(OUTPUT % "knob")
	for bar: String in BARS:
		_bar(BARS[bar]).save_png(OUTPUT % bar)
	quit()


## The art at `source`, twice its size, saved as `name`.
func _double(source: String, name: String) -> void:
	var image := _read(source)
	image.resize(image.get_width() * 2, image.get_height() * 2, Image.INTERPOLATE_NEAREST)
	image.save_png(OUTPUT % name)


func _read(name: String) -> Image:
	var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE % name))
	image.convert(Image.FORMAT_RGBA8)
	return image


## `source` drawn at `size` as a nine-slice: corners kept, edges and centre repeated.
func _nine(source: Image, size: Vector2i) -> Image:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for x in size.x:
		for y in size.y:
			image.set_pixel(x, y, source.get_pixel(_from(x, size.x, source.get_width()),
					_from(y, size.y, source.get_height())))
	return image


func _from(at: int, size: int, source: int) -> int:
	if at < MARGIN:
		return at
	if at >= size - MARGIN:
		return source - (size - at)
	return MARGIN + (at - MARGIN) % (source - 2 * MARGIN)


## 8x8: a 2 px dark outline, a light line on top and a darker lower third.
func _bar(color: Color) -> Image:
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(UiPalette.OUTLINE)
	for row: Array in [[2, color.lightened(0.3)], [3, color], [4, color], [5, color.darkened(0.3)]]:
		image.fill_rect(Rect2i(2, row[0], 4, 1), row[1])
	return image
