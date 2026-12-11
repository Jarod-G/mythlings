class_name FilterChips
extends SideScroll
## The one filter or sort line (E11-4): chips in a row scrolled sideways, one chosen at a time and
## filled gold. Display only.

## The player chose the chip `id`.
signal chosen(id: String)

const CHIP_SIZE := Vector2(48, 48)
const SEPARATION := 8

var _row := HBoxContainer.new()
var _chips := {}  # id -> Button, in order
var _selected := ""


func _init() -> void:
	super()
	_row.add_theme_constant_override("separation", SEPARATION)
	add_child(_row)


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
		(_chips[id] as Button).theme_type_variation = &"PrimaryButton" if id == _selected else &""
