class_name LivingBackground
extends Control
## The moving background of a sheet at 5 stars (#900): particles of the element drawn by code over
## its still picture, in whole pixels at 2x, behind the islet. Still (nothing drawn) until
## `set_element` turns it on, with "Reduce motion", and when hidden. Display only.

const PIXEL := 2.0
const SEED := 900
const COUNT := 32
## Seconds between two far bolts, and how long one stays. Never a full screen flash.
const BOLT_EVERY := 3.7
const BOLT_SECONDS := 0.15

var _element := ""
var _on := false
var _time := 0.0
## One {x, phase, speed} per particle, the same every time, in shares of the picture.
var _seeds: Array[Vector3] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_TOP_WIDE)
	offset_bottom = ScreenBanner.SIZE.y
	clip_contents = true
	var rng := Rng.new(SEED)
	for i in COUNT:
		_seeds.append(Vector3(rng.next_float(), rng.next_float(), rng.float_range(0.6, 1.4)))
	set_process(false)


## Draws `element_id` while `on`.
func set_element(element_id: String, on: bool) -> void:
	_element = element_id
	_on = on
	_update()


func get_element() -> String:
	return _element


func is_moving() -> bool:
	return is_processing()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_update()


func _update() -> void:
	set_process(_on and is_visible_in_tree() and not Motion.is_reduced())
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if not is_processing():
		return
	match _element:
		"flame":
			_glow(Vector2(0.5, 0.75), Color("ff8a2a"), 90.0)
			_motes(Color("ffb347"), -0.12, 8.0, 24)
			_motes(Color("ff5a2a"), -0.08, 5.0, 8, 24)
		"tide":
			_ripples(Color("bfeaff"))
			_bubbles(Color("d8f4ff"))
		"sylve":
			_leaves()
			_fireflies(Color("eaff7a"))
		"rock":
			_stones()
			_motes(Color("ffd86b"), -0.05, 6.0, 20)
		"storm":
			_rain()
			_bolt()
		"frost":
			_aurora()
			_motes(Color.WHITE, 0.08, 10.0, COUNT)
		"light":
			_glow(Vector2(0.5, 0.45), Color("fff0b0"), 110.0)
			_motes(Color("fff6c8"), -0.05, 4.0, 24)
		_:
			_mist()


## A pixel block at `at`, snapped to the grid of the art.
func _block(at: Vector2, color: Color, wide := 1, high := 1) -> void:
	draw_rect(Rect2(at.snapped(Vector2.ONE * PIXEL), Vector2(wide, high) * PIXEL), color)


## The place of particle `i` falling (`fall` > 0) or rising, in pictures per second.
func _place(i: int, fall: float, sway: float) -> Vector2:
	var seed := _seeds[i]
	var y := fposmod(seed.y + _time * fall * seed.z, 1.0) * size.y
	return Vector2(seed.x * size.x + sin(_time * seed.z + seed.y * TAU) * sway, y)


func _motes(color: Color, fall: float, sway: float, count: int, from := 0) -> void:
	for i in range(from, from + count):
		var alpha := 0.55 + 0.4 * sin(_time * 2.0 * _seeds[i].z + i)
		_block(_place(i, fall, sway), Color(color, alpha))


func _glow(share: Vector2, color: Color, radius: float) -> void:
	var breath := 1.0 + 0.12 * sin(_time * 1.3)
	for i in 4:
		draw_circle(share * size, radius * breath * (1.0 - i * 0.22), Color(color, 0.035))


func _ripples(color: Color) -> void:
	for i in 3:
		var share := fposmod(_time * 0.25 + i / 3.0, 1.0)
		var radius := Vector2(40.0 + 120.0 * share, 6.0 + 18.0 * share)
		for step in 48:
			var at := Vector2(size.x / 2.0, size.y * 0.55) + Vector2.from_angle(TAU * step / 48.0) * radius
			_block(at, Color(color, 0.5 * (1.0 - share)))


func _bubbles(color: Color) -> void:
	for i in 16:
		var at := _place(i, -0.09, 6.0)
		var tint := Color(color, 0.7)
		if i % 3 == 0:
			_block(at + Vector2(PIXEL, 0), tint, 2)
			_block(at + Vector2(PIXEL, 3 * PIXEL), tint, 2)
			_block(at + Vector2(0, PIXEL), tint, 1, 2)
			_block(at + Vector2(3 * PIXEL, PIXEL), tint, 1, 2)
		else:
			_block(at, tint)


func _leaves() -> void:
	for i in 14:
		var at := _place(i, 0.07, 18.0)
		var color := Color("8fcf5a") if i % 2 == 0 else Color("c9e06a")
		var turned := sin(_time * 2.0 + i) > 0.0
		_block(at, color, 3, 1)
		_block(at + Vector2(PIXEL, -PIXEL if turned else PIXEL), color.darkened(0.25), 2, 1)


func _fireflies(color: Color) -> void:
	for i in range(14, 26):
		var seed := _seeds[i]
		var at := Vector2(seed.x * size.x, size.y * (0.2 + 0.6 * seed.y)) \
				+ Vector2(sin(_time * seed.z + i), cos(_time * 0.7 * seed.z + i)) * 12.0
		var alpha := maxf(sin(_time * 2.2 * seed.z + i * 2.0), 0.0)
		_block(at, Color(color, alpha))
		_block(at - Vector2.ONE * PIXEL, Color(color, alpha * 0.2), 3, 3)


func _stones() -> void:
	for i in range(20, 26):
		var seed := _seeds[i]
		var side := 0.04 + 0.24 * seed.x if i % 2 == 0 else 0.72 + 0.24 * seed.x
		var at := Vector2(side * size.x, size.y * (0.2 + 0.5 * seed.y) + sin(_time * seed.z + i) * 6.0)
		_block(at, Color("8a7d6d"), 5, 3)
		_block(at + Vector2(PIXEL, -PIXEL), Color("b3a692"), 3, 1)
		_block(at + Vector2(PIXEL, 3 * PIXEL), Color("5c5248"), 3, 1)


func _rain() -> void:
	for i in COUNT:
		var at := _place(i, 0.9, 0.0)
		for j in 4:
			_block(at + Vector2(-j, j * 2) * PIXEL, Color(0.7, 0.82, 1.0, 0.25 + j * 0.1), 1, 2)


## A small far bolt, high on one side.
func _bolt() -> void:
	if fposmod(_time, BOLT_EVERY) > BOLT_SECONDS:
		return
	var seed := _seeds[int(_time / BOLT_EVERY) % COUNT]
	var at := Vector2(size.x * (0.1 + 0.8 * seed.x), size.y * 0.06)
	for i in 12:
		at += Vector2(PIXEL * (1.0 if (i / 3) % 2 == 0 else -2.0), PIXEL * 2.0)
		_block(at, Color("fff7c0"), 1, 2)


func _aurora() -> void:
	for x in range(0, int(size.x), 8):
		var wave := sin(x * 0.021 + _time * 0.6)
		var top := size.y * (0.1 + 0.05 * wave)
		var color := Color("5affc0").lerp(Color("8a7bff"), 0.5 + 0.5 * sin(x * 0.013 - _time * 0.4))
		draw_rect(Rect2(x, top, 8, 24.0 + 12.0 * wave), Color(color, 0.13))
		draw_rect(Rect2(x, top + 8, 8, 8), Color(color, 0.1))


func _mist() -> void:
	for i in 10:
		var seed := _seeds[i]
		var x := fposmod(seed.x * size.x + _time * 9.0 * seed.z, size.x + 160.0) - 80.0
		var at := Vector2(x, size.y * (0.25 + 0.55 * seed.y))
		for j in 3:
			_block(at + Vector2(j * 10, -j * 4), Color(0.9, 0.93, 1.0, 0.09), 30 - j * 6, 4)
