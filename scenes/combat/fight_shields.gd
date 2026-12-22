class_name FightShields
extends Control
## The shields of the replay (#760): a pixel art shield springs up in front of its monster, on the
## enemy's side, then holds as a faint outline; a blocked hit brings it back solid with sparks and a
## recoil; a broken one cracks into pieces; one that just ends fades. Drawn from a pixel map, no
## image is loaded. Durations are real seconds at x1, divided by the replay speed. Display only.

enum State { GAIN, HOLD, BLOCK, BREAK, FADE }

## o outline, g gold rim, f face, h shine.
const ART: PackedStringArray = [
	"oooooooooooooooo",
	"oggggggggggggggo",
	"oghhfffffffffggo",
	"oghffffggfffffgo",
	"oghffffggfffffgo",
	"oghffggggggfffgo",
	"ogfffggggggfffgo",
	"ogfffffggfffffgo",
	"ogfffffggfffffgo",
	".ogffffggffffgo.",
	".ogffffffffffgo.",
	"..ogffffffffgo..",
	"...ogffffffgo...",
	"....oggffggo....",
	".....oggggo.....",
	"......oooo......",
]
const PIXEL := 2.0
const SECONDS := {State.GAIN: 0.6, State.BLOCK: 0.35, State.BREAK: 0.55, State.FADE: 0.3}
const SPRING_SECONDS := 0.25
const FLASH_SECONDS := 0.12
const RECOIL_PIXELS := 5.0
const FAINT := 0.4
const PIECES := 8
const SPARKS := 6
## Between two shields springing up at the start of a fight, all up within 0.3 s.
const STAGGER := 0.06
const SEED := 760

var _shields := {}  # uid -> {view, facing, state, age, speed, wait, seeds}
var _rng := Rng.new(SEED)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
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
	var seeds: Array[Vector2] = []
	for i in PIECES:
		seeds.append(Vector2(_rng.next_float(), _rng.next_float()))
	_shields[view.uid] = {"view": view, "facing": facing, "state": state, "age": 0.0,
			"speed": speed, "wait": delay / speed, "seeds": seeds}
	_wake()


func _wake() -> void:
	set_process(true)
	queue_redraw()


## The middle of the shield at rest: in front of the monster, on the enemy's side.
func _anchor(shield: Dictionary) -> Vector2:
	var picture: Rect2 = shield["view"].get_picture().get_global_rect()
	var y := picture.position.y + picture.size.y * (0.3 if shield["facing"] < 0 else 0.7)
	return Vector2(picture.get_center().x, y) - global_position


func _draw() -> void:
	var still := Motion.is_reduced()
	for shield: Dictionary in _shields.values():
		var view: CombatUnitView = shield["view"]
		if not is_instance_valid(view) or (shield["wait"] > 0.0 and shield["state"] == State.GAIN):
			continue
		var at := _anchor(shield)
		var size_px := PIXEL * (1.5 if view.is_boss() else 1.0)
		var age: float = shield["age"]
		# A hit still on its way: the shield waits as it was.
		var state: int = shield["state"] if shield["wait"] <= 0.0 else State.HOLD
		match state:
			State.HOLD:
				_draw_shield(at, size_px, FAINT)
			State.GAIN:
				var grow := 1.0
				if not still and age < SPRING_SECONDS:
					var share := age / SPRING_SECONDS
					grow = share * 1.6 if share < 0.75 else lerpf(1.2, 1.0, (share - 0.75) * 4.0)
				var fade := clampf((SECONDS[State.GAIN] - age) / 0.2, 0.0, 1.0)
				_draw_shield(at, size_px * grow, lerpf(FAINT, 1.0, fade))
			State.BLOCK:
				var share := age / SECONDS[State.BLOCK]
				# Pushed toward its monster, then back.
				var push := 0.0 if still else RECOIL_PIXELS * sin(PI * minf(share * 1.5, 1.0))
				var middle := at + Vector2(0, -shield["facing"] * push)
				_draw_shield(middle, size_px, lerpf(1.0, FAINT, maxf(share * 2.0 - 1.0, 0.0)),
						age < FLASH_SECONDS)
				if not still:
					_draw_sparks(shield, at + Vector2(0, shield["facing"] * 14.0), share)
			State.BREAK:
				if still:
					_draw_shield(at, size_px, 1.0 - age / SECONDS[State.BREAK])
				else:
					_draw_pieces(shield, at, size_px, age / SECONDS[State.BREAK])
			State.FADE:
				_draw_shield(at, size_px, FAINT * (1.0 - age / SECONDS[State.FADE]))


static func _color(key: String) -> Color:
	match key:
		"g":
			return UiPalette.FRAME
		"f":
			return UiPalette.SECONDARY
		"h":
			return UiPalette.PARCHMENT
	return UiPalette.OUTLINE


## Faint, only the rim shows.
func _draw_shield(at: Vector2, size_px: float, alpha: float, white := false) -> void:
	var origin := at - Vector2(ART[0].length(), ART.size()) * size_px / 2.0
	for row in ART.size():
		for column in ART[row].length():
			var key := ART[row][column]
			if key == "." or (alpha <= FAINT and key in ["f", "h"]):
				continue
			var color := UiPalette.PARCHMENT if white and key != "o" else _color(key)
			draw_rect(Rect2(origin + Vector2(column, row) * size_px, Vector2.ONE * size_px),
					Color(color, alpha))


## The crack: eight blocks of the shield fly apart, fall and fade.
func _draw_pieces(shield: Dictionary, at: Vector2, size_px: float, share: float) -> void:
	var origin := at - Vector2(ART[0].length(), ART.size()) * size_px / 2.0
	for piece in PIECES:
		var corner := Vector2i(piece % 2 * 8, piece / 2 * 4)
		var seed_point: Vector2 = shield["seeds"][piece]
		var out := Vector2((piece % 2 * 2 - 1) * (20.0 + seed_point.x * 30.0),
				(piece / 2 - 1.5) * 12.0 - seed_point.y * 20.0)
		var offset := out * share + Vector2(0, 90.0 * share * share)
		for row in range(corner.y, corner.y + 4):
			for column in range(corner.x, corner.x + 8):
				var key := ART[row][column]
				if key != ".":
					draw_rect(Rect2(origin + Vector2(column, row) * size_px + offset,
							Vector2.ONE * size_px), Color(_color(key), 1.0 - share))


func _draw_sparks(shield: Dictionary, at: Vector2, share: float) -> void:
	for i in SPARKS:
		var seed_point: Vector2 = shield["seeds"][i]
		var out := Vector2.from_angle((0.15 + seed_point.x * 0.7) * PI) \
				* Vector2(1, shield["facing"])
		var from := at + out * (8.0 + 22.0 * share)
		draw_line(from, from + out * (8.0 * (1.0 - share) + 2.0),
				Color(UiPalette.GLOW, 1.0 - share), 2.0)
