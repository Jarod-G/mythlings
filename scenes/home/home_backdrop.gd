class_name HomeBackdrop
extends Control
## The idle auto-battle behind Home (E10-13), on the path of a twilight forest (`HomeScenery`):
## the team on the left and little wild monsters coming from the right, hit, popped into sparkles
## and dropping coins and sparkles that fly into the chest. A picture only: no combat, nothing is won here. Seeded,
## so a seed always plays the same loop. It runs only while shown, capped at `MAX_FPS`.

## A coin or a sparkle reached the chest.
signal coin_landed

const MAX_FPS := 30
const SCENE_SEED := 243
## Feet of the five team monsters: x from the left, y from the middle of the path. A shallow arc
## in front of the Storyteller.
const TEAM_SPOTS: Array[Vector2] = [Vector2(28, -6), Vector2(58, 10), Vector2(89, 18),
		Vector2(120, 10), Vector2(150, -6)]
## The spots a team of N takes, centred on the arc.
const TEAM_PLACES := {1: [2], 2: [1, 3], 3: [1, 2, 3], 4: [0, 1, 3, 4], 5: [0, 1, 2, 3, 4]}
const FRONT_X := 188.0
## Feet of the Storyteller, behind the team.
const CONTEUR_X := 89.0
const CONTEUR_Y := -24.0
const WILD_GAP := 34.0
const WILD_SPEED := 60.0
const WILD_KINDS: Array[String] = ["slime", "wisp", "bat"]
const WILD_HITS := 2
const WAVE_SIZE := Vector2i(2, 4)
const ATTACK_SECONDS := 0.7
const SPARK_SECONDS := 0.5
const DROP_SECONDS := 0.8
const SPARKS := 6
## Sparkles following each coin into the chest, one after the other.
const TRAIL := 3
const TRAIL_GAP := 0.08
const WILD_SHADOW := 14.0
const TEAM_SHADOW := 17.0
const WILD_STRIP := "res://assets/sprites/home_%s.png"
const WILD_FPS := 6.0
const HIT_SECONDS := 0.15
const HIT_SQUASH := 0.25
const SPARK := Color("f4ecd0")

## Where the drops fly to, in local coordinates.
var chest_point := Vector2.ZERO

var _rng := Rng.new(SCENE_SEED)
var _time := 0.0
var _cooldown := ATTACK_SECONDS
var _wild: Array[Dictionary] = []  # {kind, x, hits}
var _sparks: Array[Dictionary] = []  # {at, age}
var _drops: Array[Dictionary] = []  # {from, age (negative before it leaves), coin}
var _team := PackedStringArray()
var _bodies: Array[Control] = []
var _motions: Array[UnitMotion] = []
var _popups := CombatPopups.new()
var _reduce_motion := false
var _app_paused := false
var _previous_fps := -1


var _place := ""
## kind -> strip: a texture drawn must be kept, or the canvas shows a white square.
var _strips := {}
## Behind the team, casting on each monster (E16-15).
var _conteur := HomeConteur.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	_conteur.visible = false
	add_child(_conteur)
	add_child(_conteur.fx)
	_popups.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_popups)


func _ready() -> void:
	resized.connect(_place_team)
	_update_running()


func _exit_tree() -> void:
	_cap_fps(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		_update_running()
		if not is_visible_in_tree():
			_conteur.rewind()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_app_paused = true
		_update_running()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = false
		_update_running()


func _process(delta: float) -> void:
	step(delta)


## The monsters of the saved team, at most five.
## The region of the next level: its colours, if it has its own.
func set_place(place: String) -> void:
	_place = place
	queue_redraw()


func get_place() -> String:
	return _place


func set_team(monster_ids: PackedStringArray) -> void:
	if monster_ids == _team:
		return
	_team = monster_ids.duplicate()
	for body in _bodies:
		remove_child(body)
		body.queue_free()
	_bodies.clear()
	_motions.clear()
	for id in _team.slice(0, TEAM_SPOTS.size()):
		var body := Control.new()
		body.mouse_filter = MOUSE_FILTER_IGNORE
		var frames := MonsterSprites.frames_for(id)
		if frames:
			var sprite := AnimatedSprite2D.new()
			sprite.sprite_frames = frames
			sprite.animation = &"idle"
			# The body's origin is the monster's feet.
			var factor := MonsterDisplay.scale_of(id)
			sprite.scale = Vector2.ONE * factor
			sprite.position = Vector2(0,
					-(MonsterSprites.FRAME_SIZE / 2.0 - MonsterSprites.FEET_GAP) * factor)
			body.add_child(sprite)
		add_child(body)
		_bodies.append(body)
		_motions.append(UnitMotion.new(body))
	_place_team()
	_update_running()


func get_team() -> PackedStringArray:
	return _team


## The node of each monster shown, in the order of the team (its sprite is its child).
func get_bodies() -> Array[Control]:
	return _bodies


## True while monster `index` (team order) is out on a lunge.
func is_lunging(index: int) -> bool:
	return index >= 0 and index < _motions.size() and _motions[index].is_moving()


func get_conteur() -> HomeConteur:
	return _conteur


## Freezes the loop on a still picture with a wave in sight.
func set_reduce_motion(reduce: bool) -> void:
	_reduce_motion = reduce
	_conteur.set_still(reduce)
	if reduce:
		if _wild.is_empty():
			step(0.0)
		for i in _wild.size():
			_wild[i]["x"] = FRONT_X + i * WILD_GAP
		for motion in _motions:
			motion.settle()
		_popups.clear()
		queue_redraw()
	_update_running()


func is_running() -> bool:
	return is_processing()


## Plays `delta` seconds of the loop.
func step(delta: float) -> void:
	_time += delta
	_conteur.step(delta)
	if _wild.is_empty():
		for i in _rng.int_range(WAVE_SIZE.x, WAVE_SIZE.y):
			_wild.append({"kind": _rng.pick(WILD_KINDS), "x": size.x + 20.0 + i * WILD_GAP,
					"hits": WILD_HITS})
	for i in _wild.size():
		_wild[i]["x"] = maxf(_wild[i]["x"] - WILD_SPEED * delta, FRONT_X + i * WILD_GAP)
	for list: Array[Dictionary] in [_sparks, _drops]:
		for item in list:
			item["age"] += delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s["age"] < SPARK_SECONDS)
	var flying := _drops.filter(func(d: Dictionary) -> bool: return d["age"] < DROP_SECONDS)
	var landed := _drops.size() - flying.size()
	_drops = flying
	for i in landed:
		coin_landed.emit()
	_cooldown -= delta
	if _cooldown <= 0.0 and _wild[0]["x"] <= FRONT_X and not _bodies.is_empty():
		_cooldown = ATTACK_SECONDS
		_attack()
	queue_redraw()


## What the loop holds, for tests.
func snapshot() -> Dictionary:
	return {"time": _time, "wild": _wild.duplicate(true), "drops": _drops.size()}


func _attack() -> void:
	var attacker := _rng.int_range(0, _bodies.size() - 1)
	var target := Vector2(_wild[0]["x"], _path_y(_wild[0]["x"]) - 16.0)
	_motions[attacker].lunge(target - _bodies[attacker].position, 1.0)
	if is_inside_tree():
		_popups.pop(str(attacker), tr("ui.combat.attack"), get_global_transform()
				* (_bodies[attacker].position + Vector2(0, -56)), CombatPopups.Style.ATTACK, 1.0)
	_wild[0]["hits"] -= 1
	_wild[0]["hit_at"] = _time
	if _wild[0]["hits"] <= 0:
		_wild.remove_at(0)
		_sparks.append({"at": target, "age": 0.0})
		_drops.append({"from": target, "age": 0.0, "coin": true})
		for i in TRAIL:
			var from := target + Vector2.from_angle(TAU * i / TRAIL) * 16.0
			_drops.append({"from": from, "age": -TRAIL_GAP * (i + 1), "coin": false})


func _update_running() -> void:
	var shown := is_inside_tree() and is_visible_in_tree()
	var running := shown and not _app_paused and not _reduce_motion
	set_process(running)
	_cap_fps(shown)
	for body in _bodies:
		for sprite: AnimatedSprite2D in body.get_children():
			if running:
				sprite.play()
			else:
				sprite.pause()


func _cap_fps(capped: bool) -> void:
	if capped and _previous_fps < 0:
		_previous_fps = Engine.max_fps
		Engine.max_fps = MAX_FPS
	elif not capped and _previous_fps >= 0:
		Engine.max_fps = _previous_fps
		_previous_fps = -1


func _path_y(x: float) -> float:
	return HomeScenery.path_y(size, x)


## The team on its spots along the path, the lowest in front.
func _place_team() -> void:
	for i in _bodies.size():
		var spot := TEAM_SPOTS[TEAM_PLACES[_bodies.size()][i]]
		_bodies[i].position = Vector2(spot.x, _path_y(spot.x) + spot.y)
	var ordered := _bodies.duplicate()
	ordered.sort_custom(func(a: Control, b: Control) -> bool: return a.position.y < b.position.y)
	for body: Control in ordered:
		move_child(body, -1)
	move_child(_conteur.fx, -1)
	move_child(_popups, -1)
	_place_conteur()
	queue_redraw()


## Above the middle of the team; hidden without one.
func _place_conteur() -> void:
	_conteur.visible = not _bodies.is_empty()
	_conteur.put(Vector2(CONTEUR_X, _path_y(CONTEUR_X) + CONTEUR_Y), _bodies)


## Where each team monster stands, in the order of the team.
func get_team_feet() -> PackedVector2Array:
	var feet := PackedVector2Array()
	for body in _bodies:
		feet.append(body.position)
	return feet


func _draw() -> void:
	HomeScenery.draw(self, size, _time, _place)
	for body in _bodies:
		HomeScenery.draw_shadow(self, body.position, TEAM_SHADOW)
	for i in _wild.size():
		_draw_wild(_wild[i], i)
	for spark in _sparks:
		var share: float = spark["age"] / SPARK_SECONDS
		for i in SPARKS:
			var at: Vector2 = spark["at"] + Vector2.from_angle(TAU * i / SPARKS) * 24.0 * share
			draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color(SPARK, 1.0 - share))
	for drop in _drops:
		if drop["age"] < 0.0:
			continue
		var share: float = drop["age"] / DROP_SECONDS
		var at: Vector2 = (drop["from"] as Vector2).lerp(chest_point, share * share)
		at.y -= sin(share * PI) * 40.0
		if drop["coin"]:
			draw_circle(at, 5.0, UiPalette.OUTLINE)
			draw_circle(at, 4.0, UiPalette.GOLD)
		else:
			draw_rect(Rect2(at - Vector2(1, 3), Vector2(2, 6)), SPARK)
			draw_rect(Rect2(at - Vector2(3, 1), Vector2(6, 2)), SPARK)


## A little wild monster hopping or flying over its shadow, squashed for a moment when hit.
func _draw_wild(wild: Dictionary, index: int) -> void:
	var kind: String = wild["kind"]
	var hop := 0.0 if _reduce_motion else absf(sin(_time * 6.0 + index)) * 4.0
	var feet := Vector2(wild["x"], _path_y(wild["x"]))
	HomeScenery.draw_shadow(self, feet, WILD_SHADOW)
	if not _strips.has(kind):
		_strips[kind] = load(wild_strip(kind))
	var texture: Texture2D = _strips[kind]
	var side := texture.get_height()
	var frame := 0 if _reduce_motion \
			else int(_time * WILD_FPS + index) % (texture.get_width() / side)
	var size_shown := Vector2(side, side)
	if not _reduce_motion and _time - float(wild.get("hit_at", -HIT_SECONDS)) < HIT_SECONDS:
		size_shown *= Vector2(1.0 + HIT_SQUASH, 1.0 - HIT_SQUASH)
	# The slime stands on the path, the others fly over it.
	var bottom := feet + Vector2(0, -hop + MonsterSprites.FEET_GAP) if kind == "slime" \
			else feet + Vector2(0, -31.0 - hop + size_shown.y / 2.0)
	draw_texture_rect_region(texture,
			Rect2((bottom - Vector2(size_shown.x / 2.0, size_shown.y)).round(), size_shown),
			Rect2(frame * side, 0, side, side))


## The strip of a wild monster kind.
static func wild_strip(kind: String) -> String:
	return MonsterSprites.strip_path("hollow_slime", "idle") if kind == "slime" \
			else WILD_STRIP % kind
