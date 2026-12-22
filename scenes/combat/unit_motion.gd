class_name UnitMotion
extends RefCounted
## The small moves of one monster in the replay (E8-7): it lunges, recoils, winds up and reacts to
## a heal or a shield. Only its picture moves (offset transform), never its bars or its cell.
## Durations are real seconds at x1, divided by the replay speed. Display only.

const LUNGE_PIXELS := 14.0
const LUNGE_OUT_SECONDS := 0.08
const LUNGE_BACK_SECONDS := 0.12
const RECOIL_PIXELS := 5.0
## One side to side step of the shake.
const SHAKE_SECONDS := 0.04
const WIND_UP_SCALE := 1.3
## The effects of an ultimate show after this.
const WIND_UP_SECONDS := 0.3
const HEAL_PIXELS := 8.0
const SHIELD_SCALE := 1.15
const CUE_SECONDS := 0.3
## Color is only the second sign: a heal also hops, a shield also swells.
const HEAL_TINT := Color(0.7, 1.6, 0.7)
const SHIELD_TINT := Color(0.7, 1.2, 1.8)

var _body: Control
var _tween: Tween


func _init(body: Control) -> void:
	_body = body
	body.offset_transform_enabled = true
	body.offset_transform_pivot_ratio = Vector2(0.5, 0.5)


## Toward `direction` and back.
func lunge(direction: Vector2, speed: float) -> void:
	_restart()
	_move(direction.normalized() * LUNGE_PIXELS, LUNGE_OUT_SECONDS / speed)
	_move(Vector2.ZERO, LUNGE_BACK_SECONDS / speed)


## A shake away from the hit, after `delay`.
func recoil(speed: float, delay: float = 0.0) -> void:
	if Motion.is_reduced():
		settle()
		return
	_restart(delay / speed)
	for x: float in [-RECOIL_PIXELS, RECOIL_PIXELS, -RECOIL_PIXELS / 2.0, 0.0]:
		_move(Vector2(x, 0), SHAKE_SECONDS / speed)


## Swells before an ultimate.
func wind_up(speed: float) -> void:
	_restart()
	_swell(WIND_UP_SCALE, WIND_UP_SECONDS / speed)


func heal(speed: float, delay: float = 0.0, bright: bool = true) -> void:
	_restart(delay / speed)
	if bright:
		_tint(HEAL_TINT)
	_move(Vector2(0, -HEAL_PIXELS), CUE_SECONDS / speed / 2.0)
	_move(Vector2.ZERO, CUE_SECONDS / speed / 2.0)
	_fade_tint(CUE_SECONDS / speed / 2.0)


func shield(speed: float, delay: float = 0.0, bright: bool = true) -> void:
	_restart(delay / speed)
	if bright:
		_tint(SHIELD_TINT)
	_swell(SHIELD_SCALE, CUE_SECONDS / speed)
	_fade_tint(CUE_SECONDS / speed / 2.0)


## Stops any move and puts the monster back at rest.
func settle() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	_body.offset_transform_position = Vector2.ZERO
	_body.offset_transform_scale = Vector2.ONE
	_body.modulate = Color.WHITE


func is_moving() -> bool:
	return _tween != null and _tween.is_running()


func _restart(delay: float = 0.0) -> void:
	settle()
	if not _body.is_inside_tree():
		return
	_tween = _body.create_tween()
	if delay > 0.0:
		_tween.tween_interval(delay)


func _move(offset: Vector2, seconds: float) -> void:
	if _tween:
		_tween.tween_property(_body, "offset_transform_position", offset, seconds)


func _swell(factor: float, seconds: float) -> void:
	if _tween:
		_tween.tween_property(_body, "offset_transform_scale", Vector2.ONE * factor, seconds / 2.0)
		_tween.tween_property(_body, "offset_transform_scale", Vector2.ONE, seconds / 2.0)


func _tint(color: Color) -> void:
	if _tween:
		_tween.tween_callback(_body.set_modulate.bind(color))


## Back to the monster's own colors, along the last move.
func _fade_tint(seconds: float) -> void:
	if _tween:
		_tween.parallel().tween_property(_body, "modulate", Color.WHITE, seconds)
