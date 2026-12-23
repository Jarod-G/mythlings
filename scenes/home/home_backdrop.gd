class_name HomeBackdrop
extends Control
## The camp behind Home (#857): the night picture with the druid's house of the stage, the team
## resting around the fire (it breathes, looks at the fire and hops now and then), the Storyteller by
## the house, and a light life over it: flames, sparks, fireflies, lantern glow, and gold popping from
## the chest while there is something to collect. A picture only: nothing is won here. Seeded, so a
## seed always plays the same loop. It runs only while shown, capped at `MAX_FPS`.

## A coin fell back into the chest.
signal coin_landed

const MAX_FPS := 30
const SCENE_SEED := 243
## The screen the picture was drawn for: what a taller phone adds is mostly sky.
const BASE_HEIGHT := 554.0
const SKY_SHARE := 0.6
## Screen pixels of the picture, before its offset.
const FIRE := Vector2(180, 412)
const CHEST_MOUTH := Vector2(58, 482)
const CONTEUR_FEET := Vector2(118, 320)
const LANTERNS: Array[Vector2] = [Vector2(12, 300), Vector2(348, 300)]
## Feet of the five monsters around the fire, clear of the tags and of "Jouer".
const TEAM_SPOTS: Array[Vector2] = [Vector2(102, 372), Vector2(258, 372), Vector2(130, 452),
		Vector2(230, 452), Vector2(180, 470)]
## The spots a team of N takes.
const TEAM_PLACES := {1: [2], 2: [2, 3], 3: [0, 1, 4], 4: [0, 1, 2, 3], 5: [0, 1, 2, 3, 4]}
const TEAM_SHADOW := 17.0
const HOP_EVERY := Vector2(3.0, 7.0)
const HOP_SECONDS := 0.4
const HOP_PIXELS := 8.0
const COIN_EVERY := 1.4
const COIN_SECONDS := 0.7
const SPARKS := 9
const SPARK_SECONDS := 1.6
const FIREFLIES := 14
const FADE_SECONDS := 1.4
const SPARK := Color("ffd27a")
const FLAME := Color("ff9a3c")
const FIREFLY := Color("e8f08a")
const GLOW := Color("f3b45a")
const SHADOW := Color(0, 0, 0, 0.3)

## Where the coins pop from and fall back, in local coordinates.
var chest_point := Vector2.ZERO
## True while the chest has something to collect: its gold pops out.
var chest_full := false

var _rng := Rng.new(SCENE_SEED)
var _time := 0.0
var _coin_in := COIN_EVERY
var _coins: Array[float] = []  # age of each coin in the air
var _team := PackedStringArray()
var _colours_drawn: Array = []
var _bodies: Array[Control] = []
## Per monster: seconds until the next hop, seconds into the hop (-1 on the ground).
var _hops: Array[Vector2] = []
var _reduce_motion := false
var _app_paused := false
var _previous_fps := -1
var _frame := 0
## The house fading away when the stage changes, -1 without one.
var _old_frame := -1
var _fade := 0.0
var _ground: Texture2D
var _house: Texture2D
## Behind the team, casting on each monster (E16-15).
var _conteur := HomeConteur.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	_conteur.visible = false
	add_child(_conteur)
	add_child(_conteur.fx)


func _ready() -> void:
	_ground = load(CampArt.GROUND)
	_house = load(CampArt.HOUSE)
	resized.connect(_place_team)
	_place_team()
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


## Where the picture starts on this screen.
func picture_offset() -> Vector2:
	return offset_for(size.y)


## Where the picture starts on a screen `height` high: whole pixels of the art.
static func offset_for(height: float) -> Vector2:
	var extra := maxf(height - BASE_HEIGHT, 0.0)
	return Vector2(0, floorf(extra * SKY_SHARE / CampArt.SCALE) * CampArt.SCALE)


## The house of stage `frame` (from 0).
func set_house(frame: int) -> void:
	_frame = frame
	_old_frame = -1
	queue_redraw()


func get_house() -> int:
	return _frame


## The house of `old_frame` fades into the one shown. At once with "reduce motion".
func grow_from(old_frame: int) -> void:
	if _reduce_motion:
		return
	_old_frame = old_frame
	_fade = 0.0
	queue_redraw()


func is_growing() -> bool:
	return _old_frame >= 0


## The monsters of the saved team, at most five.
func set_team(monster_ids: PackedStringArray) -> void:
	# Another colour of the same monsters draws them again too (#736).
	var colours := Array(monster_ids).map(MonsterSprites.shows_rare)
	if monster_ids == _team and colours == _colours_drawn:
		return
	_colours_drawn = colours
	_team = monster_ids.duplicate()
	for body in _bodies:
		remove_child(body)
		body.queue_free()
	_bodies.clear()
	_hops.clear()
	for id in _team.slice(0, TEAM_SPOTS.size()):
		var body := Control.new()
		body.mouse_filter = MOUSE_FILTER_IGNORE
		var frames := MonsterSprites.frames_for(id, MonsterSprites.SPRITES_DIR,
				MonsterSprites.shows_rare(id))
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
		_hops.append(Vector2(_rng.float_range(HOP_EVERY.x, HOP_EVERY.y), -1.0))
	_place_team()
	_update_running()


func get_team() -> PackedStringArray:
	return _team


## The node of each monster shown, in the order of the team (its sprite is its child).
func get_bodies() -> Array[Control]:
	return _bodies


## True while monster `index` (team order) is in the air.
func is_hopping(index: int) -> bool:
	return index >= 0 and index < _hops.size() and _hops[index].y >= 0.0


func get_conteur() -> HomeConteur:
	return _conteur


## Where each team monster stands, in the order of the team.
func get_team_feet() -> PackedVector2Array:
	var feet := PackedVector2Array()
	for i in _bodies.size():
		feet.append(_spot(i))
	return feet


## A still picture.
func set_reduce_motion(reduce: bool) -> void:
	_reduce_motion = reduce
	_conteur.set_still(reduce)
	if reduce:
		_old_frame = -1
		_coins.clear()
		for i in _hops.size():
			_hops[i].y = -1.0
		_place_team()
	_update_running()


func is_running() -> bool:
	return is_processing()


## Plays `delta` seconds of the loop.
func step(delta: float) -> void:
	_time += delta
	_conteur.step(delta)
	if _old_frame >= 0:
		_fade += delta / FADE_SECONDS
		if _fade >= 1.0:
			_old_frame = -1
	for i in _bodies.size():
		var hop := _hops[i]
		if hop.y >= 0.0:
			hop.y += delta
			if hop.y >= HOP_SECONDS:
				hop = Vector2(_rng.float_range(HOP_EVERY.x, HOP_EVERY.y), -1.0)
		else:
			hop.x -= delta
			if hop.x <= 0.0:
				hop.y = 0.0
		_hops[i] = hop
		var lift := sin(PI * hop.y / HOP_SECONDS) * HOP_PIXELS if hop.y >= 0.0 else 0.0
		_bodies[i].position = _spot(i) - Vector2(0, lift)
	for i in _coins.size():
		_coins[i] += delta
	var flying := _coins.filter(func(age: float) -> bool: return age < COIN_SECONDS)
	var landed := _coins.size() - flying.size()
	_coins.assign(flying)
	for i in landed:
		coin_landed.emit()
	if chest_full:
		_coin_in -= delta
		if _coin_in <= 0.0:
			_coin_in = COIN_EVERY
			_coins.append(0.0)
	queue_redraw()


## What the loop holds, for tests.
func snapshot() -> Dictionary:
	return {"time": _time, "coins": _coins.duplicate(), "hops": _hops.duplicate()}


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


func _spot(index: int) -> Vector2:
	return TEAM_SPOTS[TEAM_PLACES[_bodies.size()][index]] + picture_offset()


## The team around the fire, each one looking at it, the lowest in front.
func _place_team() -> void:
	for i in _bodies.size():
		_bodies[i].position = _spot(i)
		if _bodies[i].get_child_count() > 0:
			(_bodies[i].get_child(0) as AnimatedSprite2D).flip_h = _spot(i).x > FIRE.x
	var ordered := _bodies.duplicate()
	ordered.sort_custom(func(a: Control, b: Control) -> bool: return a.position.y < b.position.y)
	for body: Control in ordered:
		move_child(body, -1)
	move_child(_conteur.fx, -1)
	_conteur.visible = not _bodies.is_empty()
	_conteur.put(CONTEUR_FEET + picture_offset(), _bodies)
	queue_redraw()


func _draw() -> void:
	if _ground == null:
		return
	var at := picture_offset()
	var picture := CampArt.GROUND_SIZE * CampArt.SCALE
	# A taller phone: the sky goes on above and the grass below, never stretched art.
	draw_rect(Rect2(0, 0, size.x, at.y), _edge_colour(0))
	draw_rect(Rect2(0, at.y + picture.y, size.x, maxf(size.y - at.y - picture.y, 0.0)),
			_edge_colour(int(CampArt.GROUND_SIZE.y) - 1))
	CampArt.draw(self, _ground, _house, _frame, at)
	if _old_frame >= 0:
		CampArt.draw_house(self, _house, _old_frame, at, 1.0 - _fade)
	_draw_life(at)
	for i in _bodies.size():
		_shadow(_spot(i))
	for age in _coins:
		var share := age / COIN_SECONDS
		var from := chest_point - Vector2(sin(share * PI) * 10.0, sin(share * PI) * 34.0)
		draw_circle(from, 5.0, UiPalette.OUTLINE)
		draw_circle(from, 4.0, UiPalette.GOLD)


var _edges := {}  # picture row -> colour


func _edge_colour(row: int) -> Color:
	if not _edges.has(row):
		_edges[row] = _ground.get_image().get_pixel(0, row)
	return _edges[row]


func _shadow(feet: Vector2) -> void:
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, TEAM_SHADOW, SHADOW)
	draw_set_transform(Vector2.ZERO)


## Flames, sparks, fireflies and lantern glow; still with "reduce motion".
func _draw_life(at: Vector2) -> void:
	var time := 0.0 if _reduce_motion else _time
	var pulse := 0.5 + 0.5 * sin(time * 3.0)
	for lantern in LANTERNS:
		draw_circle(lantern + at, 18.0 + 3.0 * pulse, Color(GLOW, 0.10))
	var fire := FIRE + at
	draw_circle(fire, 30.0 + 4.0 * pulse, Color(FLAME, 0.10))
	for i in 3:
		var sway := sin(time * 7.0 + i * 2.1)
		var tip := fire + Vector2((i - 1) * 8.0 + sway * 2.0, -14.0 - 5.0 * absf(sway))
		draw_rect(Rect2(tip.round(), Vector2(4, 6)), Color(SPARK, 0.8))
	var rng := Rng.new(SCENE_SEED)
	for i in SPARKS:
		var share := fposmod(time / SPARK_SECONDS + rng.next_float(), 1.0)
		var from := fire + Vector2(rng.float_range(-12.0, 12.0) + sin(time * 2.0 + i) * 4.0,
				-16.0 - share * 56.0)
		draw_rect(Rect2(from.round(), Vector2(2, 2)), Color(SPARK, 1.0 - share))
	for i in FIREFLIES:
		var home := Vector2(rng.next_float() * size.x, at.y + rng.float_range(220.0, 520.0))
		var drift := Vector2(sin(time * 0.6 + i), cos(time * 0.8 + i * 1.7)) * 9.0
		var light := 0.35 + 0.65 * absf(sin(time * 1.3 + i * 2.0))
		draw_rect(Rect2((home + drift).round(), Vector2(2, 2)), Color(FIREFLY, light))
