class_name FishingBook
extends Control
## The page of La Pêche (#967): the odds of the player's fishing level and every fish, those not
## caught yet as shapes. Read from the core `Fishing`. Display only.

## Rarity -> colour of its names and rays.
const COLOURS := {"common": Color("e8e0d0"), "rare": Color("7fb8ff"), "epic": Color("d59bff"),
		"legendary": Color("ffd84d")}
const FISH_SIDE := Vector2(48, 27)

var _odds := GridContainer.new()
var _count := Label.new()
var _fish := GridContainer.new()
var _close := Button.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = UiPalette.BACKGROUND
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"SectionLabel"
	title.text = "ui.fishing.odds"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ScreenTemplate.apply(layout, title, _close)
	_close.pressed.connect(hide)
	_odds.columns = 2
	layout.add_child(_odds)
	_count.theme_type_variation = &"SectionLabel"
	layout.add_child(_count)
	_fish.columns = 3
	_fish.add_theme_constant_override(&"h_separation", 6)
	_fish.add_theme_constant_override(&"v_separation", 6)
	_fish.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(_fish)


func show_log(fishing: Fishing, state: PlayerState) -> void:
	for child in _odds.get_children() + _fish.get_children():
		child.free()
	var odds := fishing.chances(fishing.progress(state)["level"], "")
	for rarity: String in Fishing.RARITIES:
		var percent := str(snappedf(odds[rarity] * 100.0 / Fishing.CHANCE_TOTAL, 0.1))
		var line := _label("%s %s %%" % [tr("rarity.%s.name" % rarity),
				percent.trim_suffix(".0").replace(".", ",")], COLOURS[rarity])
		line.size_flags_horizontal = SIZE_EXPAND_FILL
		_odds.add_child(line)
	var caught: Dictionary = state.get_fishing_log()["caught"]
	var all := fishing.catalogue()
	var known := 0
	for fish: Dictionary in all:
		var seen := caught.has(fish["id"])
		known += 1 if seen else 0
		var cell := PanelContainer.new()
		cell.theme_type_variation = &"Card"
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		var box := VBoxContainer.new()
		cell.add_child(box)
		var picture := TextureRect.new()
		picture.texture = FishArt.texture(fish["id"] if seen else "")
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = FISH_SIDE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		box.add_child(picture)
		var label := _label(tr("fishing.%s.name" % fish["id"]) if seen else tr("ui.fishing.unknown"),
				COLOURS[fish["rarity"]] if seen else UiPalette.TEXT_DIM)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
		_fish.add_child(cell)
	_count.text = tr("ui.fishing.collection") % [known, all.size()]
	show()


func get_close_button() -> Button:
	return _close


func get_odds_texts() -> Array:
	return _odds.get_children().map(func(label: Label) -> String: return label.text)


func get_count_text() -> String:
	return _count.text


## The names shown, "???" for the unknown ones.
func get_fish_texts() -> Array:
	return _fish.get_children().map(
			func(cell: Node) -> String: return (cell.get_child(0).get_child(1) as Label).text)


static func _label(text: String, colour: Color) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SmallLabel"
	label.add_theme_color_override(&"font_color", colour)
	label.text = text
	return label
