class_name HomeBackdrop
extends Control
## The camp behind Home (#857): the picture of the hour (#869) with the druid's house of the stage, the team
## resting around the fire (it breathes, looks at the fire and hops now and then), and a light life
## over it: flames, sparks, lantern glow, fireflies or mist by the hour, and gold popping
## from the chest while there is something to collect. A picture only: nothing is won here. Seeded, so a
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
const LANTERNS: Array[Vector2] = [Vector2(43, 298), Vector2(318, 298)]
## Feet of the five monsters, left to right in one gentle arc before the fire (#965).
const TEAM_SPOTS: Array[Vector2] = [Vector2(52, 478), Vector2(116, 496), Vector2(180, 504),
		Vector2(244, 496), Vector2(308, 478)]
## The lowest feet, and the room "Jouer" takes under them.
const FEET_LOW := 504.0
const BOTTOM_ROOM := 90.0
## Sprites are shown like in a fight and on the placement.
const TEAM_SCALE := 2.0
## The spots a team of N takes.
const TEAM_PLACES := {1: [2], 2: [1, 3], 3: [1, 2, 3], 4: [0, 1, 3, 4], 5: [0, 1, 2, 3, 4]}
const TEAM_SHADOW := 28.0
## The Storyteller's feet by hour (picture pixels): by the door by day, on the log by the fire at
## night, where he writes (#1017).
const CONTEUR_DAY := Vector2(238, 434)
const CONTEUR_NIGHT := Vector2(122, 440)
const CONTEUR_SIDE := 96.0
const WALK_SPEED := 70.0
const NIGHT := "night"
const HOP_EVERY := Vector2(3.0, 7.0)
## A monster ready to level up waits this share of the usual time between two hops (#907).
const EAGER_WAIT := 0.5
const HOP_SECONDS := 0.4
const HOP_PIXELS := 8.0
const COIN_EVERY := 1.4
const COIN_SECONDS := 0.7
const SPARKS := 9
const SPARK_SECONDS := 1.6
const FIREFLIES := 14
const FADE_SECONDS := 1.4
const HOUR_FADE_SECONDS := 1.0
## How often the clock of the phone is looked at.
const HOUR_CHECK_SECONDS := 10.0
const MIST := Color(0.93, 0.95, 1.0, 0.10)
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
var _conteur := ConteurSprite.new()
var _walking: Tween
## Friendship of each body (`CampBonds`), and the hops of a wave still to play.
var _bonds: Array = []
var _waves := {}
## Per monster: seconds until the next hop, seconds into the hop (-1 on the ground).
var _eager: Array[int] = []
## Monsters that stay on the ground (asleep, #955).
var _resting: Array[int] = []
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
var _hour := ""
## The pictures of the hour before, while they fade out.
var _old_ground: Texture2D
var _old_house: Texture2D
var _old_edges := {}
var _hour_fade := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	_conteur.mouse_filter = MOUSE_FILTER_IGNORE
	_conteur.size = Vector2.ONE * CONTEUR_SIDE
	add_child(_conteur)


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = HOUR_CHECK_SECONDS
	timer.autostart = true
	timer.timeout.connect(refresh_hour)
	add_child(timer, false, INTERNAL_MODE_BACK)
	refresh_hour()
	resized.connect(_place_team)
	_place_team()
	_update_running()


func _exit_tree() -> void:
	_cap_fps(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		_update_running()
		refresh_hour()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_app_paused = true
		_update_running()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = false
		_update_running()
		refresh_hour()


func _process(delta: float) -> void:
	step(delta)


## Where the picture starts on this screen.
func picture_offset() -> Vector2:
	return offset_for(size.y, size.x)


## Where the picture starts on a screen: whole pixels of the art. A tall screen adds sky; a short
## one cuts it first, so that the team stays over "Jouer". A wide one centres it.
static func offset_for(height: float, width := 360.0) -> Vector2:
	var sky := maxf(height - BASE_HEIGHT, 0.0) * SKY_SHARE
	var y := minf(sky, height - BOTTOM_ROOM - FEET_LOW)
	var x := maxf(width - CampArt.GROUND_SIZE.x * CampArt.SCALE, 0.0) / 2.0
	return Vector2(floorf(x / CampArt.SCALE), floorf(y / CampArt.SCALE)) * CampArt.SCALE


## Takes the pictures of the phone's hour: they fade in over the game, at once when the loop is
## still ("reduce motion", Home not shown).
func refresh_hour() -> void:
	if not is_node_ready():
		return
	var hour := CampArt.current_hour()
	if hour == _hour:
		return
	var fades := _ground != null and is_processing()
	_old_ground = _ground if fades else null
	_old_house = _house if fades else null
	_old_edges = _edges.duplicate() if fades else {}
	_hour_fade = 0.0
	_hour = hour
	_ground = CampArt.ground_of(hour)
	_house = CampArt.house_of(hour)
	_edges.clear()
	_move_conteur(fades)
	queue_redraw()


func get_conteur() -> ConteurSprite:
	return _conteur


## Where the Storyteller stands at this hour, on this screen.
func _conteur_spot() -> Vector2:
	var feet := CONTEUR_NIGHT if _hour == NIGHT else CONTEUR_DAY
	return (picture_offset() + feet - Vector2(CONTEUR_SIDE / 2.0,
			ConteurSprite.FEET_ROW * CONTEUR_SIDE / ConteurSprite.FRAME)).round()


## He goes to his spot of the hour, walking when `walks`.
func _move_conteur(walks := false) -> void:
	if _walking:
		_walking.kill()
		_walking = null
	var spot := _conteur_spot()
	var far := _conteur.position.distance_to(spot)
	if not walks or far < 1.0:
		_conteur.position = spot
		_settle_conteur()
		return
	_conteur.play(ConteurArt.WALK)
	_walking = create_tween()
	_walking.tween_property(_conteur, "position", spot, far / WALK_SPEED)
	_walking.finished.connect(_settle_conteur)


func _settle_conteur() -> void:
	_conteur.play(ConteurArt.WRITE if _hour == NIGHT else ConteurArt.IDLE)


func get_hour() -> String:
	return _hour


func is_changing_hour() -> bool:
	return _old_ground != null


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
	var colours := Array(monster_ids).map(func(id: String) -> Array:
		return [MonsterSprites.shows_rare(id), MonsterSprites.form_of(id)])
	if monster_ids == _team and colours == _colours_drawn:
		return
	_colours_drawn = colours
	_team = monster_ids.duplicate()
	for body in _bodies:
		remove_child(body)
		body.queue_free()
	_bodies.clear()
	_hops.clear()
	_bonds.clear()
	_waves.clear()
	for id in _team.slice(0, TEAM_SPOTS.size()):
		var body := Control.new()
		body.mouse_filter = MOUSE_FILTER_IGNORE
		var frames := MonsterSprites.frames_for(id, MonsterSprites.SPRITES_DIR,
				MonsterSprites.shows_rare(id), MonsterSprites.form_of(id))
		if frames:
			var sprite := AnimatedSprite2D.new()
			sprite.sprite_frames = frames
			sprite.animation = &"idle"
			# The body's origin is the monster's feet.
			var factor := MonsterDisplay.scale_of(id) * TEAM_SCALE
			sprite.scale = Vector2.ONE * factor
			sprite.position = Vector2(0,
					-(MonsterSprites.FRAME_SIZE / 2.0 - MonsterSprites.FEET_GAP) * factor)
			body.add_child(sprite)
		add_child(body)
		_bodies.append(body)
		_hops.append(Vector2(_rng.float_range(HOP_EVERY.x, HOP_EVERY.y), -1.0))
	_place_team()
	_update_running()


## {hearts, lineage} of each team monster, in team order.
func set_bonds(bonds: Array) -> void:
	if bonds == _bonds:
		return
	_bonds = bonds.duplicate(true)
	for i in _bodies.size():
		if _bodies[i].get_child_count() > 0:
			_pose_sprite(_bodies[i].get_child(0), _bond(i))
	_place_team()
	wave()


## Those with two hearts greet the player: two small hops.
func wave() -> void:
	if _reduce_motion:
		return
	for i in _bodies.size():
		if CampBonds.waves(_bond(i)):
			_hops[i] = Vector2(0.0, 0.0)
			_waves[i] = 1


func is_waving(index: int) -> bool:
	return _waves.has(index)


func _bond(index: int) -> Dictionary:
	return _bonds[index] if index < _bonds.size() else {}


## Lying down when asleep, leaning back to look at the moon.
func _pose_sprite(sprite: AnimatedSprite2D, bond: Dictionary) -> void:
	var pose := CampBonds.pose(bond)
	if not sprite.has_meta(&"rest"):
		sprite.set_meta(&"rest", [sprite.position, sprite.scale])
	var rest: Array = sprite.get_meta(&"rest")
	var squash := 0.65 if pose == CampBonds.SLEEP else (0.88 if pose == CampBonds.SIT else 1.0)
	sprite.position = Vector2(rest[0].x, rest[0].y * squash)
	sprite.scale = Vector2(rest[1].x, rest[1].y * squash)
	sprite.rotation = 0.0
	if pose == CampBonds.MOON:
		sprite.rotation = -0.12 if sprite.flip_h else 0.12


func get_team() -> PackedStringArray:
	return _team


## The node of each monster shown, in the order of the team (its sprite is its child).
func get_bodies() -> Array[Control]:
	return _bodies


## The monsters (team order) that hop more often.
func set_eager(indices: Array[int]) -> void:
	_eager = indices.duplicate()


func is_eager(index: int) -> bool:
	return index in _eager


## The monsters (team order) that do not hop; one in the air lands first.
func set_resting(indices: Array[int]) -> void:
	_resting = indices.duplicate()


## True while monster `index` (team order) is in the air.
func is_hopping(index: int) -> bool:
	return index >= 0 and index < _hops.size() and _hops[index].y >= 0.0


## Where each team monster stands, in the order of the team.
func get_team_feet() -> PackedVector2Array:
	var feet := PackedVector2Array()
	for i in _bodies.size():
		feet.append(_spot(i))
	return feet


## A still picture.
func set_reduce_motion(reduce: bool) -> void:
	_reduce_motion = reduce
	if reduce:
		_old_frame = -1
		_end_hour_fade()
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
	if _old_ground:
		_hour_fade += delta / HOUR_FADE_SECONDS
		if _hour_fade >= 1.0:
			_end_hour_fade()
	if _old_frame >= 0:
		_fade += delta / FADE_SECONDS
		if _fade >= 1.0:
			_old_frame = -1
	for i in _bodies.size():
		var hop := _hops[i]
		if hop.y >= 0.0:
			hop.y += delta
			if hop.y >= HOP_SECONDS:
				var wait := _rng.float_range(HOP_EVERY.x, HOP_EVERY.y)
				hop = Vector2(wait * (EAGER_WAIT if i in _eager else 1.0), -1.0)
				if _waves.has(i):
					_waves.erase(i)
					hop = Vector2(0.15, -1.0)
		elif not i in _resting and not CampBonds.is_still(_bond(i)):
			hop.x -= delta
			if hop.x <= 0.0:
				hop.y = 0.0
		_hops[i] = hop
		var lift := sin(PI * hop.y / HOP_SECONDS) * HOP_PIXELS if hop.y >= 0.0 else 0.0
		var sway := sin(_time * 4.0) * 6.0 if CampBonds.pose(_bond(i)) == CampBonds.DANCE else 0.0
		_bodies[i].position = _spot(i) + Vector2(sway, -lift)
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


func _end_hour_fade() -> void:
	_old_ground = null
	_old_house = null
	_old_edges.clear()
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
	var spot: Vector2 = TEAM_SPOTS[TEAM_PLACES[_bodies.size()][index]]
	return spot + CampBonds.offset(_bond(index), spot.direction_to(FIRE)) + picture_offset()


## The team around the fire, each one looking at it, the lowest in front.
func _place_team() -> void:
	_move_conteur()
	for i in _bodies.size():
		_bodies[i].position = _spot(i)
		if _bodies[i].get_child_count() > 0:
			(_bodies[i].get_child(0) as AnimatedSprite2D).flip_h = _spot(i).x > FIRE.x
	var ordered := _bodies.duplicate()
	ordered.sort_custom(func(a: Control, b: Control) -> bool: return a.position.y < b.position.y)
	for body: Control in ordered:
		move_child(body, -1)
	queue_redraw()


func _draw() -> void:
	if _ground == null:
		return
	var at := picture_offset()
	var picture := CampArt.GROUND_SIZE * CampArt.SCALE
	# A taller phone: the sky goes on above and the grass below, never stretched art.
	if at.y > 0.0:
		draw_rect(Rect2(0, 0, size.x, at.y), _shown_edge(0))
	draw_rect(Rect2(0, at.y + picture.y, size.x, maxf(size.y - at.y - picture.y, 0.0)),
			_shown_edge(int(CampArt.GROUND_SIZE.y) - 1))
	if _old_ground:
		CampArt.draw(self, _old_ground, _old_house, _frame, at)
		CampArt.draw(self, _ground, _house, _frame, at, _hour_fade)
	else:
		CampArt.draw(self, _ground, _house, _frame, at)
	if _old_frame >= 0:
		CampArt.draw_house(self, _house, _old_frame, at, 1.0 - _fade)
	if at.x > 0.0:
		_draw_sides(at)
	_draw_life(at)
	for i in _bodies.size():
		_shadow(_spot(i))
		_draw_pose(i)
	for age in _coins:
		var share := age / COIN_SECONDS
		var from := chest_point - Vector2(sin(share * PI) * 10.0, sin(share * PI) * 34.0)
		draw_circle(from, 5.0, UiPalette.OUTLINE)
		draw_circle(from, 4.0, UiPalette.GOLD)


## The log it sits on, or the little "z" over its sleep.
func _draw_pose(index: int) -> void:
	var feet := _spot(index)
	match CampBonds.pose(_bond(index)):
		CampBonds.SIT:
			draw_rect(Rect2(feet + Vector2(-24, -6), Vector2(48, 12)), UiPalette.OUTLINE)
			draw_rect(Rect2(feet + Vector2(-22, -4), Vector2(44, 8)), Color("7a4a2a"))
		CampBonds.SLEEP:
			var drift := 0.0 if _reduce_motion else fmod(_time, 2.0) * 4.0
			var font := get_theme_default_font()
			draw_string(font, feet + Vector2(26, -58 - drift), "z", HORIZONTAL_ALIGNMENT_LEFT,
					-1, 14, UiPalette.TEXT)
			draw_string(font, feet + Vector2(34, -74 - drift), "z", HORIZONTAL_ALIGNMENT_LEFT,
					-1, 18, UiPalette.TEXT)


## A wider screen: the outer columns of the picture run to the edges.
func _draw_sides(at: Vector2) -> void:
	var height := _ground.get_height()
	var tall := height * CampArt.SCALE
	draw_texture_rect_region(_ground, Rect2(0, at.y, at.x, tall), Rect2(0, 0, 1, height))
	var right := at.x + CampArt.GROUND_SIZE.x * CampArt.SCALE
	draw_texture_rect_region(_ground, Rect2(right, at.y, size.x - right, tall),
			Rect2(_ground.get_width() - 1, 0, 1, height))


var _edges := {}  # picture row -> colour


func _edge_colour(row: int) -> Color:
	if not _edges.has(row):
		_edges[row] = _ground.get_image().get_pixel(0, row)
	return _edges[row]


## The colour beyond the picture, on its way from the hour before.
func _shown_edge(row: int) -> Color:
	var colour := _edge_colour(row)
	if _old_edges.has(row):
		return (_old_edges[row] as Color).lerp(colour, _hour_fade)
	return colour


func _shadow(feet: Vector2) -> void:
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, TEAM_SHADOW, SHADOW)
	draw_set_transform(Vector2.ZERO)


## Flames, sparks, lantern glow and what the hour brings; still with "reduce motion".
func _draw_life(at: Vector2) -> void:
	var time := 0.0 if _reduce_motion else _time
	var pulse := 0.5 + 0.5 * sin(time * 3.0)
	for lantern in LANTERNS:
		draw_circle(lantern + at, 18.0 + 3.0 * pulse, Color(GLOW, 0.10))
	var fire := FIRE + at
	draw_circle(fire, 30.0 + 4.0 * pulse, Color(FLAME, 0.10))
	CampArt.draw_fire(self, CampArt.flame_at(time), at)
	var rng := Rng.new(SCENE_SEED)
	for i in SPARKS:
		var share := fposmod(time / SPARK_SECONDS + rng.next_float(), 1.0)
		var from := fire + Vector2(rng.float_range(-12.0, 12.0) + sin(time * 2.0 + i) * 4.0,
				-40.0 - share * 56.0)
		draw_rect(Rect2(from.round(), Vector2(2, 2)), Color(SPARK, 1.0 - share))
	match _hour:
		"morning":
			_draw_mist(at, time)
		"day":
			pass  # the picture has its clouds
		_:
			_draw_fireflies(at, time, rng)


## Low bands of mist drifting over the grass.
func _draw_mist(at: Vector2, time: float) -> void:
	for i in 4:
		var y := at.y + 250.0 + i * 56.0
		var x := sin(time * 0.15 + i * 1.9) * 40.0
		draw_rect(Rect2(Vector2(x - 48.0, y).round(), Vector2(size.x + 96.0, 12)), MIST)
		draw_rect(Rect2(Vector2(x * 2.0, y - 6.0).round(), Vector2(size.x * 0.5, 24)), MIST)


func _draw_fireflies(at: Vector2, time: float, rng: Rng) -> void:
	for i in FIREFLIES:
		var home := Vector2(rng.next_float() * size.x, at.y + rng.float_range(220.0, 520.0))
		var drift := Vector2(sin(time * 0.6 + i), cos(time * 0.8 + i * 1.7)) * 9.0
		var light := 0.35 + 0.65 * absf(sin(time * 1.3 + i * 2.0))
		draw_rect(Rect2((home + drift).round(), Vector2(2, 2)), Color(FIREFLY, light))
