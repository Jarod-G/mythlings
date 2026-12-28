class_name GoalPlate
extends Button
## The goal of the moment under the currencies (#915): a picture, a title and one line. A tap leads
## there. A new goal fades in over the reached one. Display only; texts come from the goal.

const HEIGHT := 46.0
const PICTURE := Vector2(36, 36)
const FADE_SECONDS := 0.3

var _picture := TextureRect.new()
var _title := Label.new()
var _line := Label.new()
var _goal := {}


func _init() -> void:
	theme_type_variation = &"CampButton"
	focus_mode = FOCUS_NONE
	custom_minimum_size = Vector2(0, HEIGHT)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 10.0
	row.offset_right = -10.0
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_picture.custom_minimum_size = PICTURE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.size_flags_vertical = SIZE_SHRINK_CENTER
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	_line.theme_type_variation = &"SmallLabel"
	for label: Label in [_title, _line]:
		label.clip_text = true
		label.mouse_filter = MOUSE_FILTER_IGNORE
		texts.add_child(label)
	var arrow := Label.new()
	arrow.text = ">"
	arrow.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	for control: Control in [_picture, texts, arrow]:
		control.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(control)
	hide()


## `goal` as `NextGoal.of` gives it, {} for no plate.
func show_goal(goal: Dictionary, title := "", line := "", picture: Texture2D = null) -> void:
	var changed: bool = not _goal.is_empty() and goal.get("kind") != _goal.get("kind")
	_goal = goal
	if goal.is_empty():
		hide()
		return
	_title.text = title
	_line.text = line
	_picture.texture = picture
	_picture.visible = picture != null
	show()
	if changed and is_inside_tree() and not Motion.is_reduced():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, FADE_SECONDS)


func get_goal() -> Dictionary:
	return _goal


func get_title_text() -> String:
	return _title.text if visible else ""


func get_line_text() -> String:
	return _line.text if visible else ""
