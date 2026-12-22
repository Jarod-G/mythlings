class_name BossShow
extends Control
## The presence of an Echo or Titan boss under the units (#679): an aura in its element, the veil
## of its entrance and the ring of a new phase. Durations are real seconds at x1, divided by the
## replay speed. With "reduce motion" the aura stands still and nothing moves. Display only.

const ENTRANCE_SECONDS := 0.6
const FADE_SECONDS := 0.25
const DROP_PIXELS := 90.0
const VEIL_ALPHA := 0.65
const BURST_SECONDS := 0.7
const BURST_RADIUS := 170.0
const AURA_RADIUS := 78.0
const RINGS := 3
const MOTES := 10
const BREATH_SPEED := 2.0

var _view: CombatUnitView
var _color := UiPalette.MUTED
var _veil := 0.0
var _burst := -1.0  # seconds since the last phase change, -1 for none
var _burst_speed := 1.0
var _time := 0.0
var _tween: Tween


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


## Stands the aura under `view`.
func show_boss(view: CombatUnitView, element: String) -> void:
	_view = view
	_color = FightEffects.STYLES.get(element, FightEffects.PLAIN)["color"]
	_time = 0.0
	show()
	set_process(true)
	queue_redraw()


## The screen darkens and the boss lands on it; `landed` is called at the touch. Reduced motion:
## a quick fade of the boss only.
func enter(speed: float, landed: Callable) -> void:
	_kill()
	_tween = create_tween()
	if Motion.is_reduced():
		_view.modulate.a = 0.0
		_tween.tween_property(_view, "modulate:a", 1.0, FADE_SECONDS / speed)
		return
	_view.offset_transform_enabled = true
	_view.offset_transform_position = Vector2(0, -DROP_PIXELS)
	_veil = VEIL_ALPHA
	_tween.tween_property(_view, "offset_transform_position", Vector2.ZERO,
			ENTRANCE_SECONDS / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(landed)
	_tween.tween_method(_set_veil, VEIL_ALPHA, 0.0, ENTRANCE_SECONDS / speed)


## The ring thrown out by a new phase.
func burst(speed: float) -> void:
	if Motion.is_reduced():
		return
	_burst = 0.0
	_burst_speed = speed


## Ends the entrance and the burst at once.
func settle() -> void:
	_kill()
	_veil = 0.0
	_burst = -1.0
	if is_instance_valid(_view):
		_view.offset_transform_position = Vector2.ZERO
		_view.modulate.a = 1.0 if _view.is_alive() else 0.0
	queue_redraw()


func clear() -> void:
	settle()
	_view = null
	hide()
	set_process(false)


func is_bursting() -> bool:
	return _burst >= 0.0


func is_entering() -> bool:
	return _tween != null and _tween.is_running()


func _process(delta: float) -> void:
	if not Motion.is_reduced():
		_time += delta
	if _burst >= 0.0:
		_burst += delta * _burst_speed
		if _burst >= BURST_SECONDS:
			_burst = -1.0
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_view):
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _veil))
	if not _view.is_alive():
		return
	var picture := _view.get_picture().get_global_rect()
	var center := picture.get_center() - global_position
	var breath := 0.5 + 0.5 * sin(_time * BREATH_SPEED)
	for i in RINGS:
		draw_circle(center, AURA_RADIUS * (1.0 - i * 0.22) * (0.95 + breath * 0.08),
				Color(_color, 0.07 + i * 0.02))
	for i in MOTES:
		var rise := fposmod(_time * 0.35 + i * 0.618, 1.0)
		var x := sin(i * 2.4) * AURA_RADIUS * 0.85
		draw_rect(Rect2(center + Vector2(x, AURA_RADIUS * (0.7 - rise * 1.4)), Vector2(3, 3)),
				Color(_color, sin(PI * rise) * 0.8))
	if _burst >= 0.0:
		var share := _burst / BURST_SECONDS
		draw_arc(center, BURST_RADIUS * share, 0.0, TAU, 48, Color(_color, 1.0 - share), 8.0)


func _set_veil(alpha: float) -> void:
	_veil = alpha
	queue_redraw()


func _kill() -> void:
	if _tween:
		_tween.kill()
		_tween = null
