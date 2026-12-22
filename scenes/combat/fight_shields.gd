class_name FightShields
extends Control
## The shields of the replay (#760): a pixel art shield rises in front of its monster, then holds as an
## outline; a blocked hit brings it back solid with sparks; a broken one bursts; one that just ends
## fades. Strips of `assets/sprites/fx/`, loaded with the replay. Durations are real seconds at x1,
## divided by the replay speed. Display only.

enum State { GAIN, HOLD, BLOCK, BREAK, FADE }

const STRIPS := "res://assets/sprites/fx/shield_%s.png"
## Side of one frame of a strip.
const FRAME := 56
## Whole scales: the units' own, and a boss's.
const SCALE := 2
const BOSS_SCALE := 3
const SECONDS := {State.GAIN: 0.25, State.BLOCK: 0.25, State.BREAK: 0.4, State.FADE: 0.3}
## Between two shields springing up at the start of a fight, all up within 0.3 s.
const STAGGER := 0.06

var _shields := {}  # uid -> {view, facing, state, age, speed, wait}
var _rise: Texture2D = load(STRIPS % "rise")
var _hold: Texture2D = load(STRIPS % "hold")
var _block: Texture2D = load(STRIPS % "block")
var _break: Texture2D = load(STRIPS % "break")


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


## The shield of `view` appears, or shows again, after `delay`. `facing` is -1 toward the top of the
## screen (the player's side), 1 toward the bottom.
func gain(view: CombatUnitView, facing: int, speed: float, delay := 0.0) -> void:
	_set_state(view, facing, State.GAIN, speed, delay)


func block(view: CombatUnitView, facing: int, speed: float, delay := 0.0) -> void:
	_set_state(view, facing, State.BLOCK, speed, delay)


func shatter(view: CombatUnitView, facing: int, speed: float, delay := 0.0) -> void:
	_set_state(view, facing, State.BREAK, speed, delay)


## The shield of `uid` ended without a hit (or its monster fell): it fades. A break keeps going.
func end(uid: String, speed: float) -> void:
	var shield: Dictionary = _shields.get(uid, {})
	if shield.is_empty() or shield["state"] in [State.BREAK, State.FADE]:
		return
	shield.merge({"state": State.FADE, "age": 0.0, "speed": speed, "wait": 0.0}, true)
	_wake()


## A faint shield at once, without any animation (skip to result, a shield already there).
func hold(view: CombatUnitView, facing: int) -> void:
	_set_state(view, facing, State.HOLD, 1.0, 0.0)


func clear() -> void:
	_shields.clear()
	set_process(false)
	queue_redraw()


## The state of the shield of `uid`, -1 without one.
func get_state(uid: String) -> int:
	return _shields[uid]["state"] if _shields.has(uid) else -1


## Seconds before the shield of `uid` shows.
func get_wait(uid: String) -> float:
	return _shields[uid]["wait"] if _shields.has(uid) else 0.0


func step(delta: float) -> void:
	for uid: String in _shields.keys():
		var shield: Dictionary = _shields[uid]
		if shield["state"] == State.HOLD:
			continue
		if shield["wait"] > 0.0:
			shield["wait"] = maxf(shield["wait"] - delta, 0.0)
			continue
		shield["age"] += delta * shield["speed"]
		if shield["age"] >= SECONDS[shield["state"]]:
			if shield["state"] in [State.BREAK, State.FADE]:
				_shields.erase(uid)
			else:
				shield["state"] = State.HOLD
	if _shields.values().all(func(s: Dictionary) -> bool: return s["state"] == State.HOLD):
		set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	step(delta)


func _set_state(view: CombatUnitView, facing: int, state: State, speed: float,
		delay: float) -> void:
	_shields[view.uid] = {"view": view, "facing": facing, "state": state, "age": 0.0,
			"speed": speed, "wait": delay / speed}
	_wake()


func _wake() -> void:
	set_process(true)
	queue_redraw()


## The strip and the frame drawn for `state` after `age` seconds.
func _picture(state: int, age: float) -> Array:
	var strip: Texture2D = {State.GAIN: _rise, State.BLOCK: _block, State.BREAK: _break}.get(
			state, _hold)
	var frames := strip.get_width() / FRAME
	var frame := 0 if strip == _hold else mini(int(age / SECONDS[state] * frames), frames - 1)
	return [strip, frame]


func _draw() -> void:
	var still := Motion.is_reduced()
	for shield: Dictionary in _shields.values():
		var view: CombatUnitView = shield["view"]
		if not is_instance_valid(view) or (shield["wait"] > 0.0 and shield["state"] == State.GAIN):
			continue
		# A hit still on its way: the shield waits as it was.
		var state: int = shield["state"] if shield["wait"] <= 0.0 else State.HOLD
		var age: float = shield["age"]
		var alpha := 1.0
		if state == State.FADE or (still and state == State.BREAK):
			alpha = 1.0 - age / SECONDS[state]
		var picture: Array = _picture(State.HOLD if still else state, age)
		var side := FRAME * (BOSS_SCALE if view.is_boss() else SCALE)
		var middle := view.get_picture().get_global_rect().get_center() - global_position
		var rect := Rect2((middle - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side)
		# The sparks of a block face the hit, from below on an enemy.
		if state == State.BLOCK and shield["facing"] > 0:
			rect.size.y = -side
		draw_texture_rect_region(picture[0], rect,
				Rect2(picture[1] * FRAME, 0, FRAME, FRAME), Color(1, 1, 1, alpha))
