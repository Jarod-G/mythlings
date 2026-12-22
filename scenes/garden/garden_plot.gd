class_name GardenPlot
extends Button
## One plot of the Jardin de Brume (E17-10): empty soil, a growing plant (sprout, then leafy), the
## ripe reward bouncing, or a lock with the rank that opens it. Display only.

enum Stage {LOCKED, EMPTY, SPROUT, PLANT, RIPE}

const SIZE := Vector2(104, 136)
const SOIL := Color("3a2c24")
const SOIL_LOCKED := Color("241b17")
const SOIL_RIPE := Color("4a3a24")

var index := 0
var _stage := Stage.EMPTY
var _picture := TextureRect.new()
var _label := Label.new()
var _alert: Badge


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = FOCUS_NONE
	var box := VBoxContainer.new()
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 4)
	add_child(box)
	_picture.custom_minimum_size = Vector2(72, 72)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(_picture)
	_label.theme_type_variation = &"SmallLabel"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(_label)
	_alert = Badge.attach_alert(self)


## `plot` is a `Garden.view` entry; `growth` is 0..1 of the time grown; `reward_icon` the UiIcons id
## of what it pays; `text` the line under the picture.
func show_plot(plot: Dictionary, growth: float, reward_icon: String, text: String) -> void:
	if not plot["unlocked"]:
		_stage = Stage.LOCKED
	elif plot["seed"] == "":
		_stage = Stage.EMPTY
	elif plot["ready"]:
		_stage = Stage.RIPE
	else:
		_stage = Stage.SPROUT if growth < 0.5 else Stage.PLANT
	var icon: String = {Stage.LOCKED: "lock", Stage.EMPTY: "", Stage.SPROUT: "garden_sprout",
			Stage.PLANT: "garden_plant", Stage.RIPE: reward_icon}[_stage]
	_picture.texture = UiIcons.texture(icon, 24) if icon != "" else null
	_picture.custom_minimum_size = Vector2.ONE * (48 if _stage in [Stage.SPROUT, Stage.LOCKED] else 72)
	_label.text = text
	_alert.visible = _stage == Stage.RIPE
	var style := StyleBoxFlat.new()
	style.bg_color = {Stage.LOCKED: SOIL_LOCKED, Stage.RIPE: SOIL_RIPE}.get(_stage, SOIL)
	style.border_color = UiPalette.PRIMARY if _stage == Stage.RIPE else UiPalette.OUTLINE
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, style)


func get_stage() -> Stage:
	return _stage


func get_label_text() -> String:
	return _label.text


func get_picture() -> TextureRect:
	return _picture
