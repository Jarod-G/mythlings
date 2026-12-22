class_name QuestChestRow
extends HBoxContainer
## The chest of the day on the Quêtes screen (#779): the chest, how many quests are claimed and a
## bar filling with each. Ready, it shakes softly; a tap opens it, else tells what it holds.
## Display only.

signal open_requested

const CHEST_SIDE := Vector2(56, 56)
const SHAKE := 0.12
const SHAKE_SECONDS := 0.08
const SHAKE_REST := 1.2
const LIGHT_SIDE := 140.0
const LIGHT_SECONDS := 0.6

var _chest := Button.new()
var _name := Label.new()
var _count := Label.new()
var _bar := ProgressBar.new()
var _open := Button.new()
var _ready_to_open := false
var _holds := ""
var _shake: Tween


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_chest.custom_minimum_size = CHEST_SIDE
	_chest.icon = UiIcons.texture("mine_chest", 24)
	_chest.expand_icon = true
	_chest.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chest.add_theme_constant_override("icon_max_width", 48)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		_chest.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_chest.offset_transform_enabled = true
	_chest.offset_transform_pivot_ratio = Vector2(0.5, 0.8)
	_chest.pressed.connect(_on_tap)
	add_child(_chest)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	_name.theme_type_variation = &"SmallLabel"
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_name)
	_count.theme_type_variation = &"SmallLabel"
	top.add_child(_count)
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8
	_bar.theme_type_variation = &"EnergyBar"
	column.add_child(_bar)
	_open.custom_minimum_size = Vector2(88, 48)
	_open.theme_type_variation = &"PrimaryButton"
	_open.size_flags_vertical = SIZE_SHRINK_CENTER
	_open.pressed.connect(_on_tap)
	add_child(_open)


func _ready() -> void:
	_open.text = tr("ui.dailies.chest_open")


## `claimed` of the `total` quests of the day; `opened` once the chest is paid; `holds` says what
## it gives.
func show_chest(claimed: int, total: int, opened: bool, holds: String) -> void:
	_holds = holds
	_ready_to_open = not opened and total > 0 and claimed == total
	_name.text = tr("ui.dailies.chest_opened" if opened else "ui.dailies.chest")
	_count.text = tr("ui.dailies.progress") % [claimed, total]
	_bar.max_value = maxi(total, 1)
	_bar.value = claimed
	_open.visible = _ready_to_open
	_chest.modulate = Color(1, 1, 1, 0.5) if opened else Color.WHITE
	_stop_shake()
	if _ready_to_open and is_inside_tree() and not Motion.is_reduced():
		_shake = create_tween().set_loops()
		for angle: float in [-SHAKE, SHAKE, -SHAKE / 2.0, 0.0]:
			_shake.tween_property(_chest, "offset_transform_rotation", angle, SHAKE_SECONDS)
		_shake.tween_interval(SHAKE_REST)


## The lid gives way: a jump, a light and gold specks over the chest.
func play_opening() -> void:
	if Motion.is_reduced() or not is_inside_tree():
		return
	Motion.jump(_chest)
	Motion.sparkle(_chest)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(UiPalette.GOLD, 0.9), Color(UiPalette.GOLD, 0.0)])
	var light := GradientTexture2D.new()
	light.gradient = gradient
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1.0, 0.5)
	var glow := TextureRect.new()
	glow.texture = light
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	glow.top_level = true
	glow.size = Vector2.ONE * LIGHT_SIDE
	_chest.add_child(glow, false, Node.INTERNAL_MODE_BACK)
	glow.global_position = _chest.get_global_rect().get_center() - glow.size / 2.0
	var fade := glow.create_tween()
	fade.tween_property(glow, "modulate:a", 0.0, LIGHT_SECONDS)
	fade.tween_callback(glow.queue_free)


func get_chest_button() -> Button:
	return _chest


func get_open_button() -> Button:
	return _open


func is_shaking() -> bool:
	return _shake != null and _shake.is_valid()


func get_text() -> String:
	return "%s %s" % [_name.text, _count.text]


func _stop_shake() -> void:
	if _shake:
		_shake.kill()
		_shake = null
	_chest.offset_transform_rotation = 0.0


func _on_tap() -> void:
	if _ready_to_open:
		open_requested.emit()
	else:
		InfoTooltip.show_text(_chest, tr("ui.dailies.chest"), _holds)
