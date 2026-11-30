class_name HomeBackdrop
extends Control
## The idle auto-battle behind Home (E10-13): a moonlit forest clearing in three drifting layers,
## the team on the left and little wild monsters coming from the right, hit, popped into sparkles
## and dropping coins and sparkles that fly into the chest. A picture only: no combat, nothing is won here. Seeded,
## so a seed always plays the same loop. It runs only while shown, capped at `MAX_FPS`.

## A coin or a sparkle reached the chest.
signal coin_landed

const MAX_FPS := 30
const SCENE_SEED := 243
## Height of the ground above the bottom edge: the Play button and the chest stay under it.
const GROUND_MARGIN := 96.0
## Feet of the five team monsters: x from the left, y from the ground.
const TEAM_SPOTS: Array[Vector2] = [Vector2(28, -16), Vector2(52, 4), Vector2(88, -22),
		Vector2(112, 0), Vector2(148, -10)]
const FRONT_X := 188.0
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
## Drift of the far, middle and near layers, in pixels per second.
const DRIFT: Array[float] = [2.0, 5.0, 9.0]
const SKY := Color("1e1636")
const SKY_LOW := Color("3b2a55")
const MOON := Color("f4ecd0")
const TREES: Array[Color] = [Color("2c2145"), Color("1f1832"), Color("140f21")]
const GROUND := Color("17121c")
const FOG := Color(0.75, 0.7, 0.9, 0.07)
const MUSHROOM := Color("7ee0c0")
const LANTERN := Color("f3b45a")
const WILD_COLORS := {"slime": Color("6fb86a"), "wisp": Color("8fd3ff"), "bat": Color("8a5aa8")}

## Where the drops fly to, in local coordinates.
var chest_point := Vector2.ZERO

var _rng := Rng.new(SCENE_SEED)
var _time := 0.0
var _cooldown := ATTACK_SECONDS
var _wild: Array[Dictionary] = []  # {kind, x, hits}
var _sparks: Array[Dictionary] = []  # {at, age}
var _drops: Array[Dictionary] = []  # {from, age (negative before it leaves), coin}
var _trees: Array[Array] = []  # per layer: {x (share of the width), height, width}
var _team := PackedStringArray()
var _bodies: Array[Control] = []
var _motions: Array[UnitMotion] = []
var _popups := CombatPopups.new()
var _reduce_motion := false
var _app_paused := false
var _previous_fps := -1


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var scenery := Rng.new(SCENE_SEED)
	for layer in DRIFT.size():
		var trees: Array = []
		for i in 7:
			trees.append({"x": (i + scenery.next_float()) / 7.0,
					"height": scenery.float_range(70.0, 130.0) + layer * 20.0,
					"width": scenery.float_range(28.0, 52.0)})
		_trees.append(trees)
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
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_app_paused = true
		_update_running()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = false
		_update_running()


func _process(delta: float) -> void:
	step(delta)


## The monsters of the saved team, at most five.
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
			sprite.position = Vector2(0, -MonsterSprites.FRAME_SIZE / 2.0)
			body.add_child(sprite)
		add_child(body)
		_bodies.append(body)
		_motions.append(UnitMotion.new(body))
	move_child(_popups, -1)
	_place_team()
	_update_running()


func get_team() -> PackedStringArray:
	return _team


## Freezes the loop on a still picture with a wave in sight.
func set_reduce_motion(reduce: bool) -> void:
	_reduce_motion = reduce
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
	var target := Vector2(_wild[0]["x"], _ground() - 16.0)
	_motions[attacker].lunge(target - _bodies[attacker].position, 1.0)
	if is_inside_tree():
		_popups.pop(str(attacker), tr("ui.combat.attack"), get_global_transform()
				* (_bodies[attacker].position + Vector2(0, -56)), CombatPopups.Style.ATTACK, 1.0)
	_wild[0]["hits"] -= 1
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


func _ground() -> float:
	return size.y - GROUND_MARGIN


func _place_team() -> void:
	for i in _bodies.size():
		_bodies[i].position = Vector2(0, _ground()) + TEAM_SPOTS[i]
	queue_redraw()


func _draw() -> void:
	var ground := _ground()
	draw_rect(Rect2(0, 0, size.x, ground), SKY)
	draw_rect(Rect2(0, ground * 0.6, size.x, ground * 0.4), SKY_LOW)
	var moon := Vector2(size.x * 0.74, 140.0)
	draw_circle(moon, 52.0, Color(MOON, 0.12))
	draw_circle(moon, 36.0, MOON)
	for layer in DRIFT.size():
		_draw_trees(layer, ground)
		draw_rect(Rect2(0, ground - 70.0 + layer * 24.0, size.x, 18.0), FOG)
	draw_rect(Rect2(0, ground - 12.0, size.x, size.y - ground + 12.0), GROUND)
	for i in 5:
		var at := Vector2(20.0 + i * 79.0, ground + 6.0 + (i % 2) * 10.0)
		draw_circle(at, 10.0, Color(MUSHROOM, 0.15))
		draw_rect(Rect2(at + Vector2(-1.5, 0), Vector2(3, 6)), MOON.darkened(0.3))
		draw_circle(at, 4.0, MUSHROOM)
	for i in 3:
		var at := Vector2(50.0 + i * 130.0, ground - 110.0 + sin(_time * 1.5 + i * 2.0) * 5.0)
		draw_circle(at, 12.0, Color(LANTERN, 0.18))
		draw_rect(Rect2(at - Vector2(4, 5), Vector2(8, 10)), LANTERN)
	for i in _wild.size():
		_draw_wild(_wild[i], i, ground)
	for spark in _sparks:
		var share: float = spark["age"] / SPARK_SECONDS
		for i in SPARKS:
			var at: Vector2 = spark["at"] + Vector2.from_angle(TAU * i / SPARKS) * 24.0 * share
			draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color(MOON, 1.0 - share))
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
			draw_rect(Rect2(at - Vector2(1, 3), Vector2(2, 6)), MOON)
			draw_rect(Rect2(at - Vector2(3, 1), Vector2(6, 2)), MOON)


func _draw_trees(layer: int, ground: float) -> void:
	var span := size.x + 80.0
	for tree: Dictionary in _trees[layer]:
		var x := fposmod(tree["x"] * span - _time * DRIFT[layer], span) - 40.0
		var height: float = tree["height"]
		var width: float = tree["width"]
		var top := Vector2(x, ground - height)
		draw_colored_polygon(PackedVector2Array([Vector2(x - width / 2.0, ground), top,
				Vector2(x + width / 2.0, ground)]), TREES[layer])
		# A twisted branch.
		draw_polyline(PackedVector2Array([top + Vector2(0, height * 0.5),
				top + Vector2(width * 0.5, height * 0.35), top + Vector2(width * 0.45, height * 0.2)]),
				TREES[layer], 4.0)


func _draw_wild(wild: Dictionary, index: int, ground: float) -> void:
	var kind: String = wild["kind"]
	var color: Color = WILD_COLORS[kind]
	var hop := absf(sin(_time * 6.0 + index)) * 4.0
	var at := Vector2(wild["x"], ground - 12.0 - hop - (0.0 if kind == "slime" else 18.0))
	if kind == "bat":
		for side: float in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([at, at + Vector2(18.0 * side, -8.0 + hop),
					at + Vector2(12.0 * side, 5.0)]), color)
	elif kind == "wisp":
		draw_circle(at, 15.0, Color(color, 0.25))
	draw_circle(at, 10.0, color)
	for side: float in [-4.0, 4.0]:
		draw_circle(at + Vector2(side - 2.0, -2.0), 2.0, GROUND)
