class_name GardenPlot
extends Button
## One bed of Le Jardin (E17-10, #718): the plant of its seed at three stages (sprout under half of
## the time, growing, ripe and swaying), brambles when locked, and a plate under it. The bed itself
## is part of the background picture. Display only.

enum Stage {LOCKED, EMPTY, SPROUT, PLANT, RIPE}

## The bed of the picture at 2x, plus the plate.
const SIZE := Vector2(102, 100)
## Where the plant picture goes, from the bed.
const PLANT_AT := Vector2(-4, -28)
const PLANT_SIZE := Vector2(108, 104)
const PLATE_TOP := 70.0
const PLATE_HEIGHT := 30.0
const SWAY_RADIANS := 0.07
const ART := "res://assets/sprites/ambiance/%s.png"

var index := 0
var _stage := Stage.EMPTY
var _picture := TextureRect.new()
var _plate := PanelContainer.new()
var _icon := TextureRect.new()
var _label := Label.new()
var _alert: Badge
var _time := 0.0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = FOCUS_NONE
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_picture.position = PLANT_AT
	_picture.size = PLANT_SIZE
	_picture.pivot_offset = Vector2(PLANT_SIZE.x / 2.0, PLANT_SIZE.y - 16.0)
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_picture)
	_plate.position = Vector2(8, PLATE_TOP)
	_plate.size = Vector2(SIZE.x - 16, PLATE_HEIGHT)
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_plate)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override(&"separation", 4)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	_plate.add_child(line)
	_icon.texture = UiIcons.texture("lock", 16)
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(_icon)
	_label.theme_type_variation = &"SmallLabel"
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(_label)
	_alert = Badge.attach_alert(self)


## `plot` is a `Garden.view` entry; `growth` is 0..1 of the time grown; `text` the plate's words.
func show_plot(plot: Dictionary, growth: float, text: String) -> void:
	if not plot["unlocked"]:
		_stage = Stage.LOCKED
	elif plot["seed"] == "":
		_stage = Stage.EMPTY
	elif plot["ready"]:
		_stage = Stage.RIPE
	else:
		_stage = Stage.SPROUT if growth < 0.5 else Stage.PLANT
	match _stage:
		Stage.LOCKED:
			_picture.texture = load(ART % "plot_brambles")
		Stage.EMPTY:
			_picture.texture = null
		_:
			var step: int = {Stage.SPROUT: 1, Stage.PLANT: 2, Stage.RIPE: 3}[_stage]
			_picture.texture = load(ART % ("plant_%s_%d" % [plot["seed"], step]))
	if _stage != Stage.RIPE:
		_picture.rotation = 0.0
	_label.text = text
	_icon.visible = _stage == Stage.LOCKED
	_alert.visible = _stage == Stage.RIPE
	var ripe := _stage == Stage.RIPE
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PRIMARY if ripe else Color(UiPalette.PANEL, 0.92)
	box.border_color = UiPalette.PRIMARY_EDGE if ripe else UiPalette.OUTLINE
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	_plate.add_theme_stylebox_override(&"panel", box)
	# Dark ink on amber: the theme's outline and shadow would smear it.
	if ripe:
		_label.add_theme_color_override(&"font_color", UiPalette.PRIMARY_TEXT)
		_label.add_theme_constant_override(&"outline_size", 0)
		_label.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
	else:
		_label.remove_theme_color_override(&"font_color")
		_label.remove_theme_constant_override(&"outline_size")
		_label.remove_theme_color_override(&"font_shadow_color")


func get_stage() -> Stage:
	return _stage


func get_label_text() -> String:
	return _label.text


func get_picture() -> TextureRect:
	return _picture


func _process(delta: float) -> void:
	if _stage != Stage.RIPE or not is_visible_in_tree() or Motion.is_reduced():
		return
	_time += delta
	_picture.rotation = sin(_time * 2.4 + index) * SWAY_RADIANS
