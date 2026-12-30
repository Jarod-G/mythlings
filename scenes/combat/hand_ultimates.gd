class_name HandUltimates
extends Control
## Trial (Jarod, 30/12): the player fires the ultimates. A monster whose gauge is full glows and
## waits for a tap on it. After a cast, the others have a few seconds to chain on it: a ring closes
## on them, and each link of the chain hits harder. Display and taps only: the fight is computed
## again by the engine with the taps so far.

## `uid` was tapped with its gauge full.
signal cast_requested(uid: String)

const RING := 46.0
const RING_CLOSED := 26.0
const GLOW_SPEED := 5.0
const TEXT_SECONDS := 1.0

## Seconds left to chain on the last cast, and the whole window.
var _left := 0.0
var _window := 1.0
## The monsters already in the chain: each counts once.
var _chained := {}
var _buttons := {}  # uid -> Button
var _views := {}  # uid -> CombatUnitView
var _ready_uids := {}
var _time := 0.0
var _text := Label.new()
## Held: a texture loaded while drawing would show as a white square.
var _bolt := UiIcons.texture("skill_ultimate", 24)


func _init(window: float) -> void:
	_window = window
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_text.theme_type_variation = &"TitleLabel"
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	_text.modulate.a = 0.0
	add_child(_text)


func add_unit(uid: String, view: CombatUnitView) -> void:
	_views[uid] = view
	var button := Button.new()
	button.flat = true
	button.focus_mode = FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(_tap.bind(uid))
	add_child(button)
	_buttons[uid] = button


func get_button(uid: String) -> Button:
	return _buttons.get(uid)


## `waiting`: the monsters with a full gauge, by uid.
func show_ready(waiting: Dictionary) -> void:
	_ready_uids = waiting
	for uid: String in _buttons:
		var button: Button = _buttons[uid]
		var picture: Control = (_views[uid] as CombatUnitView).get_parent()
		button.global_position = picture.global_position
		button.size = picture.size
		button.disabled = not waiting.has(uid)


## `chain`: 1 for a lone ultimate, 2 and more when it follows another in time.
func show_cast(uid: String, chain: int, blast := false) -> void:
	if chain < 2:
		_chained = {}
	_chained[uid] = true
	_left = _window
	if chain < 2:
		return
	_text.text = tr("ui.trial.combo") % chain
	if blast:
		_text.text = "%s  ×%d" % [tr("ui.trial.blast"), chain]
	_text.size = Vector2(size.x, 40)
	_text.position = Vector2(0, size.y * 0.5 - 40)
	_text.pivot_offset = _text.size / 2.0
	_text.modulate.a = 1.0
	var tween := create_tween()
	if not Motion.is_reduced():
		_text.scale = Vector2.ONE * 1.6
		tween.tween_property(_text, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK) \
				.set_ease(Tween.EASE_OUT)
	tween.tween_interval(TEXT_SECONDS)
	tween.tween_property(_text, "modulate:a", 0.0, 0.25)


## The window closes with the time of the fight, not the one of the screen.
func pass_time(seconds: float) -> void:
	_left = maxf(_left - seconds, 0.0)


func can_chain(uid: String) -> bool:
	return _left > 0.0 and not _chained.has(uid)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for uid: String in _ready_uids:
		if not _views.has(uid):
			continue
		var picture := (_views[uid] as CombatUnitView).get_picture()
		var middle := picture.get_global_rect().get_center() - global_position
		var pulse := 0.0 if Motion.is_reduced() else 0.5 + 0.5 * sin(_time * GLOW_SPEED)
		draw_circle(middle, RING_CLOSED + 6.0 * pulse, Color(UiPalette.GOLD, 0.10 + 0.10 * pulse))
		draw_arc(middle, RING_CLOSED + 6.0, 0.0, TAU, 32, UiPalette.GOLD, 3.0)
		if can_chain(uid):
			var share := _left / _window
			draw_arc(middle, lerpf(RING_CLOSED + 6.0, RING, share), 0.0, TAU, 32, Color.WHITE, 3.0)
		if _bolt:
			var at := (middle + Vector2(-12, -RING - 14.0 - 4.0 * pulse)).round()
			draw_texture_rect(_bolt, Rect2(at, Vector2(24, 24)), false)


func _tap(uid: String) -> void:
	if _ready_uids.has(uid):
		_ready_uids.erase(uid)
		_buttons[uid].disabled = true
		cast_requested.emit(uid)
