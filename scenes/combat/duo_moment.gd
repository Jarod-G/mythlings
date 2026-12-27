class_name DuoMoment
extends Control
## The moment of a duo (#800): a golden thread joins the two monsters, both step forward, the name
## of the duo shows in the title font, then the hit lands. As long as an ultimate moment, and like
## it divided by the replay speed; a `full` one also darkens the ground and slows the fight.
## `ground` goes under the units, this node over them. With reduced motion the thread and the name
## only show: nothing moves. Display only.

const LENGTH := UltimateMoment.LENGTH
## When the thread is whole and the hit lands.
const LANDS := UltimateMoment.LANDS
const STEP_PIXELS := 14.0
const NAME_FONT := 22
const NEW_FONT := 14
const LABEL_GAP := 2.0
const NEW_KEY := "ui.combat.new_duo"

## Under the units: the darkened ground.
var ground := Control.new()

var _duos: Array[Dictionary] = []  # {a, b (CombatUnitView), age, speed, full, still, label}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	ground.draw.connect(_draw_ground)
	set_process(false)


## `duo`: {a, b (CombatUnitView), side, name, new (first time ever), speed, full, still, wait
## (seconds at x1 before it starts)}.
func play(duo: Dictionary) -> void:
	var entry := duo.duplicate()
	entry["age"] = -float(duo.get("wait", 0.0))
	entry["label"] = _build_label(duo["name"], duo["new"])
	_duos.append(entry)
	set_process(true)
	_apply(entry)
	_redraw()


## How fast the replay clock runs now.
func time_scale() -> float:
	return UltimateMoment.SLOW if _duos.any(func(duo: Dictionary) -> bool:
		return duo["full"] and duo["age"] >= 0.0) else 1.0


func is_playing() -> bool:
	return not _duos.is_empty()


## Real seconds until the last moment ends.
func time_left() -> float:
	var left := 0.0
	for duo in _duos:
		left = maxf(left, (LENGTH - duo["age"]) / duo["speed"])
	return left


## The texts shown now, "Nouveau duo !" before the name it belongs to.
func get_label_texts() -> Array:
	var texts := []
	for duo in _duos:
		if duo["label"].visible:
			for label: Label in duo["label"].find_children("*", "Label", true, false):
				texts.append(label.text)
	return texts


## Ends every moment at once (skip to result, new fight).
func clear() -> void:
	for duo in _duos:
		_end(duo)
	_duos.clear()
	set_process(false)
	_redraw()


func step(delta: float) -> void:
	for duo in _duos:
		duo["age"] += delta * duo["speed"]
		if duo["age"] >= LENGTH:
			_end(duo)
		else:
			_apply(duo)
	_duos = _duos.filter(func(duo: Dictionary) -> bool: return duo["age"] < LENGTH)
	if _duos.is_empty():
		set_process(false)
	_redraw()


func _process(delta: float) -> void:
	step(delta)


func _redraw() -> void:
	queue_redraw()
	ground.queue_redraw()


## The step forward of both monsters and the place of the name, at the age of `duo`.
func _apply(duo: Dictionary) -> void:
	var started: bool = duo["age"] >= 0.0
	var forward := Vector2(0, -STEP_PIXELS if duo["side"] == "player" else STEP_PIXELS)
	for view: Control in [duo["a"], duo["b"]]:
		view.offset_transform_enabled = true
		view.offset_transform_position = forward * (0.0 if duo["still"] or not started \
				else _presence(duo["age"]))
	var label: Control = duo["label"]
	label.visible = started
	if started:
		_place_label(label, duo["a"].get_global_rect(), duo["b"].get_global_rect())


func _end(duo: Dictionary) -> void:
	for view: Variant in [duo["a"], duo["b"]]:
		if is_instance_valid(view):
			view.offset_transform_position = Vector2.ZERO
	var label: Control = duo["label"]
	remove_child(label)
	label.queue_free()


## Between the two monsters, above the higher one, inside the screen; under another name already
## there.
func _place_label(label: Control, a: Rect2, b: Rect2) -> void:
	label.reset_size()
	var middle := (a.get_center().x + b.get_center().x) / 2.0 - global_position.x
	var box := Rect2(Vector2(middle - label.size.x / 2.0,
			minf(a.position.y, b.position.y) - global_position.y - label.size.y - LABEL_GAP),
			label.size)
	box.position.x = clampf(box.position.x, 0.0, maxf(size.x - box.size.x, 0.0))
	box.position.y = maxf(box.position.y, 0.0)
	for duo in _duos:
		var other: Control = duo["label"]
		if other == label:
			break
		if other.visible and box.intersects(other.get_rect()):
			box.position.y = other.get_rect().end.y + LABEL_GAP
	label.position = box.position.round()


func _build_label(text: String, is_new: bool) -> Control:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiPalette.OUTLINE, 0.9)
	style.border_color = DuoThread.GOLD
	style.set_border_width_all(1)
	style.set_content_margin_all(2)
	style.content_margin_left = 8
	style.content_margin_right = 8
	panel.add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	panel.add_child(box)
	if is_new:
		var told := Label.new()
		told.text = tr(NEW_KEY)
		told.add_theme_font_size_override(&"font_size", NEW_FONT)
		told.add_theme_color_override(&"font_color", UiPalette.GLOW)
		told.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(told)
	var title := Label.new()
	title.text = text
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", NAME_FONT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	add_child(panel)
	return panel


## Rises fast, holds, then leaves.
static func _presence(age: float) -> float:
	return clampf(minf(age / 0.12, (LENGTH - age) / 0.2), 0.0, 1.0)


func _draw_ground() -> void:
	for duo in _duos:
		if duo["full"] and duo["age"] >= 0.0:
			ground.draw_rect(Rect2(Vector2.ZERO, ground.size),
					Color(0, 0, 0, UltimateMoment.DIM_ALPHA * _presence(duo["age"])))


func _draw() -> void:
	for duo in _duos:
		var age: float = duo["age"]
		if age < 0.0:
			continue
		var ends := PackedVector2Array()
		for view: CombatUnitView in [duo["a"], duo["b"]]:
			ends.append(view.get_picture().get_global_rect().get_center() - global_position)
		DuoThread.draw_thread(self, ends[0], ends[1], _presence(age),
				1.0 if duo["still"] else age / (LANDS * 0.6))
