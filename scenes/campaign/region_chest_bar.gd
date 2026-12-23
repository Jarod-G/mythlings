class_name RegionChestBar
extends Control
## The stars of a region and its chests along them (#806): dark until reached, lit and beating
## when ready, checked once opened. A tap opens a ready chest, else tells what it holds.
## Display only.

signal open_requested(stars: int)

const SIDE := Vector2(44, 44)

var _bar := ProgressBar.new()
var _buttons := {}  # threshold -> Button
var _chests := {}  # threshold -> {opened, ready, holds}
var _most := 1


func _init() -> void:
	custom_minimum_size.y = SIDE.y
	mouse_filter = MOUSE_FILTER_IGNORE
	_bar.show_percentage = false
	_bar.theme_type_variation = &"EnergyBar"
	_bar.set_anchors_and_offsets_preset(PRESET_HCENTER_WIDE)
	_bar.offset_top = -4
	_bar.offset_bottom = 4
	add_child(_bar)
	resized.connect(_place)


## `chests` is threshold -> {opened: bool, ready: bool, holds: String}.
func show_chests(stars: int, most: int, chests: Dictionary) -> void:
	_most = maxi(most, 1)
	_bar.max_value = _most
	_bar.value = stars
	_chests = chests
	for threshold: int in _buttons.keys():
		if not chests.has(threshold):
			_buttons[threshold].queue_free()
			_buttons.erase(threshold)
	for threshold: int in chests:
		var button: Button = _buttons.get(threshold)
		if button == null:
			button = _chest_button(threshold)
		var chest: Dictionary = chests[threshold]
		button.self_modulate = Color.WHITE if chest["ready"] or chest["opened"] \
				else Color(0.45, 0.45, 0.45)
		button.get_child(0).visible = chest["opened"]
		if chest["ready"]:
			Motion.pulse(button)
		else:
			Motion.stop_loop(button)
	_place()


func get_chest_button(threshold: int) -> Button:
	return _buttons.get(threshold)


func is_checked(threshold: int) -> bool:
	return _buttons[threshold].get_child(0).visible


func _chest_button(threshold: int) -> Button:
	var button := Button.new()
	button.size = SIDE
	button.icon = UiIcons.texture("mine_chest", 24)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(_on_tap.bind(threshold))
	var check := Control.new()
	check.mouse_filter = MOUSE_FILTER_IGNORE
	check.set_anchors_preset(PRESET_FULL_RECT)
	check.draw.connect(func() -> void:
		var tick := PackedVector2Array([Vector2(22, 30), Vector2(28, 36), Vector2(40, 22)])
		check.draw_polyline(tick, UiPalette.OUTLINE, 7.0)
		check.draw_polyline(tick, UiPalette.SECONDARY, 3.0))
	button.add_child(check)
	add_child(button)
	_buttons[threshold] = button
	return button


func _place() -> void:
	for threshold: int in _buttons:
		var x := size.x * threshold / _most - SIDE.x / 2.0
		_buttons[threshold].position = Vector2(clampf(x, 0.0, size.x - SIDE.x),
				(size.y - SIDE.y) / 2.0).round()


func _on_tap(threshold: int) -> void:
	var chest: Dictionary = _chests[threshold]
	if chest["ready"]:
		open_requested.emit(threshold)
	else:
		InfoTooltip.show_text(_buttons[threshold], tr("ui.campaign.chest_title") % threshold,
				chest["holds"])
