class_name FilterChips
extends SideScroll
## The one filter or sort line (E11-4): chips in a row scrolled sideways, one chosen at a time and
## filled gold. Display only.

## The player chose the chip `id`.
signal chosen(id: String)

const CHIP_SIZE := Vector2(48, 48)
const SEPARATION := 8
## A round icon chip, without a word.
const ROUND_SIZE := Vector2(44, 44)
## Held this long, a round chip says its name.
const LONG_PRESS := 0.5
const DIMMED := Color(1, 1, 1, 0.5)

var _row := HBoxContainer.new()
var _chips := {}  # id -> Button, in order
var _selected := ""


func _init() -> void:
	super()
	_row.add_theme_constant_override("separation", SEPARATION)
	add_child(_row)


## The chips share the whole width, as the segments of one control: nothing to scroll. Call after
## the chips are added.
func set_filled(separation := 2) -> void:
	_row.size_flags_horizontal = SIZE_EXPAND_FILL
	_row.add_theme_constant_override("separation", separation)
	for chip: Button in _chips.values():
		chip.size_flags_horizontal = SIZE_EXPAND_FILL


## A small word before the chips, naming what the line filters.
func set_caption(text: String) -> void:
	var caption := Label.new()
	caption.text = text
	caption.theme_type_variation = &"SmallLabel"
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_row.add_child(caption)
	_row.move_child(caption, 0)


## Adds a chip; the first one starts chosen.
func add_chip(id: String, text: String) -> void:
	var chip := Button.new()
	chip.text = text
	chip.custom_minimum_size = CHIP_SIZE
	chip.focus_mode = FOCUS_NONE
	# Lets a drag scroll the line.
	chip.mouse_filter = MOUSE_FILTER_PASS
	chip.pressed.connect(func() -> void:
		select(id)
		chosen.emit(id))
	_row.add_child(chip)
	_chips[id] = chip
	if _chips.size() == 1:
		_selected = id
	_paint()


## Adds a round chip showing only `icon`; `label` is its tooltip, accessible name and what a long
## press says. The chosen one is ringed with `ring`, the others are dimmed.
func add_icon_chip(id: String, icon: Texture2D, label: String, ring: Color) -> void:
	add_chip(id, "")
	var chip := get_chip(id)
	chip.custom_minimum_size = ROUND_SIZE
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	chip.icon = icon
	chip.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.expand_icon = true
	chip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chip.tooltip_text = label
	chip.accessibility_name = label
	chip.set_meta(&"ring", ring)
	var hold := Timer.new()
	hold.one_shot = true
	hold.wait_time = LONG_PRESS
	chip.add_child(hold)
	chip.button_down.connect(func() -> void: hold.start())
	chip.button_up.connect(hold.stop)
	hold.timeout.connect(func() -> void: InfoTooltip.show_text(chip, label, ""))
	_paint()


## Marks `id` as chosen, without a signal; an unknown id changes nothing.
func select(id: String) -> void:
	if _chips.has(id):
		_selected = id
		_paint()


func get_selected() -> String:
	return _selected


func set_chip_text(id: String, text: String) -> void:
	(_chips[id] as Button).text = text


func get_chip(id: String) -> Button:
	return _chips[id]


func get_ids() -> Array:
	return _chips.keys()


func _paint() -> void:
	for id: String in _chips:
		var chip: Button = _chips[id]
		if chip.has_meta(&"ring"):
			_paint_round(chip, id == _selected)
		else:
			chip.theme_type_variation = &"SelectedButton" if id == _selected else &""


func _paint_round(chip: Button, chosen_one: bool) -> void:
	var ring: Color = chip.get_meta(&"ring")
	var box := StyleBoxFlat.new()
	box.bg_color = Color(ring, 0.35) if chosen_one else UiPalette.PANEL
	box.set_border_width_all(3 if chosen_one else 0)
	box.border_color = ring
	box.set_corner_radius_all(int(ROUND_SIZE.x / 2.0))
	box.set_content_margin_all(8)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		chip.add_theme_stylebox_override(state, box)
	chip.modulate = Color.WHITE if chosen_one else DIMMED
