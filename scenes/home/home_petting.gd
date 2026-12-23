class_name HomePetting
extends Control
## Petting the monsters on Home (#711): a tap on a team monster makes it hop with rising hearts,
## a tap on the Conteur a nod and golden sparkles. Pure pleasure: nothing is won or counted, and the
## loop of `HomeBackdrop` is not touched. Laid over the backdrop, it only takes taps on them.
## Display only.

## The reaction of monster `index` (team order) or CONTEUR starts.
signal petted(index: int)

const CONTEUR := -1
const NONE := -2
## Half of the 48 px touch area.
const REACH := 24.0
## From the feet to the middle of a monster.
const MIDDLE := Vector2(0, -20)
const SECONDS := 0.8
const HOP_SECONDS := 0.35
const HOP_PIXELS := 7.0
const SQUASH := 0.15
const NOD_PIXELS := 3.0
const RISE_PIXELS := 24.0
const SPARKS := 6
const HEART := ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
const PIXEL := 2.0
const HEART_COLOR := Color("e5707f")
const VIBRATE_MS := 20
const CUE := &"ui_toggle"
const CUE_PITCH := 1.5

var _backdrop: HomeBackdrop
## target -> {age, queued, waiting (for its own hop to end), sprite, position, scale}
var _reactions := {}


func _init(backdrop: HomeBackdrop) -> void:
	_backdrop = backdrop
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	set_process(false)


## The monster or Conteur under `point`, the closest one; NONE outside them.
func target_at(point: Vector2) -> int:
	var best := NONE
	var best_distance := INF
	var bodies := _backdrop.get_bodies()
	var middles := {}
	for i in bodies.size():
		middles[i] = bodies[i].position + MIDDLE
	var conteur := _backdrop.get_conteur()
	if conteur.visible:
		middles[CONTEUR] = conteur.position + HomeConteur.FEET + MIDDLE
	for target: int in middles:
		var offset: Vector2 = point - middles[target]
		if absf(offset.x) > REACH or absf(offset.y) > REACH:
			continue
		if offset.length() < best_distance:
			best = target
			best_distance = offset.length()
	return best


func _has_point(point: Vector2) -> bool:
	return target_at(point) != NONE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pet(target_at(event.position))
		accept_event()


## One reaction at a time for each, and at most one more waiting.
func pet(target: int) -> void:
	if target == NONE:
		return
	if _reactions.has(target):
		_reactions[target]["queued"] = not _reactions[target]["waiting"]
		return
	_reactions[target] = {"age": 0.0, "queued": false, "waiting": true}
	set_process(true)
	advance(0.0)


func is_reacting(target: int) -> bool:
	return _reactions.has(target) and not _reactions[target]["waiting"]


func is_waiting(target: int) -> bool:
	return _reactions.has(target) and (_reactions[target]["waiting"] or _reactions[target]["queued"])


func advance(delta: float) -> void:
	for target: int in _reactions.keys():
		var reaction: Dictionary = _reactions[target]
		if reaction["waiting"]:
			if not _backdrop.is_hopping(target):
				_start(target, reaction)
			continue
		reaction["age"] += delta
		if reaction["age"] < SECONDS:
			_pose(target, reaction)
			continue
		_rest(target, reaction)
		if reaction["queued"]:
			_reactions[target] = {"age": 0.0, "queued": false, "waiting": true}
		else:
			_reactions.erase(target)
	set_process(not _reactions.is_empty())
	queue_redraw()


func _process(delta: float) -> void:
	advance(delta)


func _start(target: int, reaction: Dictionary) -> void:
	reaction["waiting"] = false
	reaction["age"] = 0.0
	var sprite := _sprite_of(target)
	if sprite:
		reaction["sprite"] = sprite
		reaction["position"] = sprite.position
		reaction["scale"] = sprite.scale
	var audio := AudioDirector.of(self)
	if target == CONTEUR:
		audio.play_sfx(CUE, CUE_PITCH)
	else:
		audio.play_cry(_backdrop.get_team()[target])
	audio.vibrate(VIBRATE_MS)
	petted.emit(target)


## A hop then a squash on landing; a nod of the Conteur. Still with "Reduce motion".
func _pose(target: int, reaction: Dictionary) -> void:
	if Motion.is_reduced():
		return
	var age: float = reaction["age"]
	if target == CONTEUR:
		var doll := _backdrop.get_conteur().sprite
		doll.offset_transform_enabled = true
		doll.offset_transform_position.y = NOD_PIXELS * absf(sin(TAU * minf(age / HOP_SECONDS, 1.0)))
		return
	if not is_instance_valid(reaction.get("sprite")):
		return
	var sprite: Node2D = reaction["sprite"]
	var lift := sin(PI * minf(age / HOP_SECONDS, 1.0))
	var land := sin(PI * clampf((age - HOP_SECONDS) / (HOP_SECONDS / 2.0), 0.0, 1.0))
	sprite.position = reaction["position"] + Vector2(0, -HOP_PIXELS * lift)
	sprite.scale = reaction["scale"] * Vector2(1.0 + SQUASH * land, 1.0 - SQUASH * land)


func _rest(target: int, reaction: Dictionary) -> void:
	if target == CONTEUR:
		_backdrop.get_conteur().sprite.offset_transform_position = Vector2.ZERO
	elif is_instance_valid(reaction.get("sprite")):
		reaction["sprite"].position = reaction["position"]
		reaction["sprite"].scale = reaction["scale"]


func _sprite_of(target: int) -> Node2D:
	var bodies := _backdrop.get_bodies()
	if target < 0 or target >= bodies.size() or bodies[target].get_child_count() == 0:
		return null
	return bodies[target].get_child(0)


## Two hearts over a monster, golden sparkles from the Conteur's grimoire.
func _draw() -> void:
	for target: int in _reactions:
		if not is_reacting(target):
			continue
		var share: float = _reactions[target]["age"] / SECONDS
		var alpha := 1.0 - share * share
		if target == CONTEUR:
			var from: Vector2 = _backdrop.get_conteur().position + HomeConteur.FEET + HomeConteur.BOOK
			for i in SPARKS:
				var at := from + Vector2.from_angle(TAU * i / SPARKS) * (6.0 + 14.0 * share)
				draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color(UiPalette.GOLD, alpha))
			continue
		if target >= _backdrop.get_bodies().size():
			continue
		var rise := 0.0 if Motion.is_reduced() else RISE_PIXELS * share
		var top := _backdrop.get_bodies()[target].position + Vector2(0, -46 - rise)
		_draw_heart(top + Vector2(-13, 0), alpha)
		_draw_heart(top + Vector2(3, -8), alpha)


func _draw_heart(at: Vector2, alpha: float) -> void:
	for y in HEART.size():
		for x in HEART[y].length():
			if HEART[y][x] == "1":
				draw_rect(Rect2(at + Vector2(x, y) * PIXEL, Vector2(PIXEL, PIXEL)),
						Color(HEART_COLOR, alpha))
