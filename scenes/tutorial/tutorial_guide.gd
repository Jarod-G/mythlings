class_name TutorialGuide
extends Control
## The Storyteller's guidance over the game (E10-7, E12-1): everything but the highlighted controls is
## dimmed, with one line in a bubble that can be skipped. The dimming never takes a touch, so the
## player can't get stuck. A step that points at nothing has "next"; a longer tutorial can be skipped.
## Display only: `TutorialProgress` says what to show.

const DIM := Color(0, 0, 0, 0.6)
const MARGIN := 8.0
## Room around the highlighted controls.
const PADDING := 4.0
## Height kept free under a bubble at the bottom: the navigation bar.
const BOTTOM_CLEARANCE := 92.0

## The screen shown now, as the triggers of the tutorials name it, "" to stay out of the way.
var screen_source: Callable = func() -> String: return ""
## The facts the triggers may wait for (`Tutorials.facts`).
var facts_source: Callable = func() -> PackedStringArray: return PackedStringArray()
## The controls to highlight for a target of the data; none leaves the screen undimmed.
var targets_source: Callable = func(_target: String) -> Array[Control]: return []
## An empty control of the screen where the bubble of a step goes, null to place it freely. The
## guide gives it the height of the bubble, so that it covers nothing.
var slot_source: Callable = func(_id: String) -> Control: return null

var _progress: TutorialProgress
var _shown := ""
var _focus := Rect2()
var _slot: Control
var _bubble := PanelContainer.new()
var _line := Label.new()
## Skips a longer tutorial, or closes a single line.
var _button := Button.new()
var _next := Button.new()


func _init(progress: TutorialProgress) -> void:
	_progress = progress


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	var header := HBoxContainer.new()
	var speaker := Label.new()
	speaker.text = tr("speaker.storyteller.name")
	speaker.theme_type_variation = &"SectionLabel"
	speaker.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(speaker)
	_button.custom_minimum_size = Vector2(112, 48)
	_button.pressed.connect(dismiss)
	_next.custom_minimum_size = Vector2(112, 48)
	_next.text = tr("ui.tutorial.next")
	_next.pressed.connect(advance)
	header.add_child(_next)
	header.add_child(_button)
	box.add_child(header)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_line)
	_bubble.add_child(box)
	add_child(_bubble)
	hide()


func _process(_delta: float) -> void:
	refresh()


## Follows the screen shown and the controls on it.
func refresh() -> void:
	var screen: String = screen_source.call()
	var id := "" if screen == "" else _progress.visit(screen, facts_source.call())
	if id != _shown:
		_shown = id
		visible = id != ""
		_free_slot()
		if visible:
			_show_line(id)
	if not visible:
		return
	if get_index() < get_parent().get_child_count() - 1:
		move_to_front()
	_focus = _rect_of(targets_source.call(_progress.rules().step(id)["target"]))
	_slot = slot_source.call(id)
	_place_bubble()
	queue_redraw()


## "Skip" ends the tutorial shown; on a single line, the button reads it.
func dismiss() -> void:
	_progress.skip(_progress.tutorial_of(_shown))
	refresh()


## "Next": the step shown is read, the one after it waits for its screen.
func advance() -> void:
	_progress.next(_shown)
	refresh()


## The step shown, "" when hidden.
func get_shown() -> String:
	return _shown


func get_line_text() -> String:
	return _line.text


func get_button() -> Button:
	return _button


## The highlighted area, empty when nothing is dimmed.
func get_focus_rect() -> Rect2:
	return _focus


func get_next_button() -> Button:
	return _next


func get_bubble() -> Control:
	return _bubble


func _show_line(step_id: String) -> void:
	var rules := _progress.rules()
	var data := rules.step(step_id)
	var single := rules.chain(_progress.tutorial_of(step_id)).size() == 1
	_line.text = tr(data["text_key"])
	_button.text = tr("ui.tutorial.ok" if single else "ui.story.skip")
	_next.visible = not single and data["target"] == "" and data["next"] != ""


func _draw() -> void:
	if not _focus.has_area():
		return
	var end := _focus.end
	draw_rect(Rect2(0, 0, size.x, _focus.position.y), DIM)
	draw_rect(Rect2(0, end.y, size.x, size.y - end.y), DIM)
	draw_rect(Rect2(0, _focus.position.y, _focus.position.x, _focus.size.y), DIM)
	draw_rect(Rect2(end.x, _focus.position.y, size.x - end.x, _focus.size.y), DIM)
	draw_rect(_focus, UiPalette.GOLD, false, 2.0)


func _free_slot() -> void:
	if is_instance_valid(_slot):
		_slot.custom_minimum_size.y = 0
	_slot = null


## The area covering the visible `targets`, in this control's coordinates.
func _rect_of(targets: Array[Control]) -> Rect2:
	var area := Rect2()
	for target in targets:
		if not target.is_visible_in_tree():
			continue
		var rect := get_global_transform().affine_inverse() * target.get_global_rect()
		area = rect if not area.has_area() else area.merge(rect)
	if not area.has_area():
		return area
	return area.grow(PADDING).intersection(Rect2(Vector2.ZERO, size))


## Where the highlight leaves the most room, above or below it; in the middle when nothing is.
func _place_bubble() -> void:
	_bubble.size = Vector2(size.x - 2 * MARGIN, 0)
	if _slot:
		_slot.custom_minimum_size.y = _bubble.size.y
		_bubble.position = Vector2(MARGIN,
				(get_global_transform().affine_inverse() * _slot.global_position).y)
		return
	var y := (size.y - _bubble.size.y) / 2.0
	if _focus.has_area():
		y = MARGIN if _focus.position.y >= size.y - _focus.end.y \
				else size.y - _bubble.size.y - BOTTOM_CLEARANCE
	_bubble.position = Vector2(MARGIN, y)
