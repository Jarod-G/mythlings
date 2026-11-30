class_name FightBackdrop
extends Control
## The scenery behind a fight (E10-20), drawn in code like the Home backdrop: one picture per place
## with slow ambient motion. Muted and dark, so that the monsters stand out (GDD §8). A picture
## only; seeded, so it always looks the same.

## The campaign regions and the modes; any other place is the forest.
const PLACES: Array[String] = ["amber_dunes", "deep_archipelago", "well", "echo", "titan"]
const SCENE_SEED := 291
## The most saturated and brightest a large surface may be.
const MAX_SATURATION := 0.55
const MAX_VALUE := 0.5
## How far the Echo scenery takes the color of the day's element.
const ECHO_TINT := 0.3
const MOTES := 24
const HORIZON := 0.42
const FOREST := "forest"
## Per place: the sky from top to horizon, the far and near shapes, the ground and the motes.
const COLORS := {
	"forest": {"sky": Color("171230"), "low": Color("2c2145"), "far": Color("241b3a"),
			"near": Color("191329"), "ground": Color("18131f"), "mote": Color("7ee0c0")},
	"amber_dunes": {"sky": Color("251a2e"), "low": Color("6e4a3a"), "far": Color("5c4030"),
			"near": Color("483123"), "ground": Color("33241b"), "mote": Color("d9b98a")},
	"deep_archipelago": {"sky": Color("0e1a2e"), "low": Color("24485a"), "far": Color("1b3444"),
			"near": Color("15293a"), "ground": Color("102232"), "mote": Color("9fd0dc")},
	"well": {"sky": Color("08080d"), "low": Color("1c1b27"), "far": Color("262431"),
			"near": Color("16151e"), "ground": Color("121118"), "mote": Color("a9a4c8")},
	"echo": {"sky": Color("120f24"), "low": Color("2a2340"), "far": Color("332b4d"),
			"near": Color("1d1830"), "ground": Color("161224"), "mote": Color("cfc4ee")},
	"titan": {"sky": Color("160f17"), "low": Color("4a2c2a"), "far": Color("35222a"),
			"near": Color("23171d"), "ground": Color("1b1215"), "mote": Color("e0a070")},
}

var _place := FOREST
var _element := ""
var _time := 0.0
var _reduce_motion := false
var _motes: Array[Vector3] = []  # x and y as shares of the screen, z the speed share


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var rng := Rng.new(SCENE_SEED)
	for i in MOTES:
		_motes.append(Vector3(rng.next_float(), rng.next_float(), rng.float_range(0.4, 1.0)))


## `place` is one of PLACES, else the forest; `element` tints the Echo.
func set_place(place: String, element := "") -> void:
	_place = place if place in PLACES else FOREST
	_element = element
	queue_redraw()


func get_place() -> String:
	return _place


## The colors drawn now: sky, low, far, near, ground, mote.
func colors() -> Dictionary:
	var result: Dictionary = COLORS[_place].duplicate()
	if _place == "echo" and UiPalette.ELEMENTS.has(_element):
		for key: String in result:
			result[key] = muted(result[key].lerp(UiPalette.element(_element), ECHO_TINT))
	return result


static func muted(color: Color) -> Color:
	return Color.from_hsv(color.h, minf(color.s, MAX_SATURATION), minf(color.v, MAX_VALUE))


## Stops the ambient motion.
func set_reduce_motion(reduce: bool) -> void:
	_reduce_motion = reduce
	set_process(not reduce)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var tint := colors()
	var horizon := size.y * HORIZON
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, horizon),
			Vector2(0, horizon)]), PackedColorArray([tint["sky"], tint["sky"], tint["low"],
			tint["low"]]))
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), tint["ground"])
	match _place:
		"amber_dunes":
			_draw_disc(Vector2(size.x * 0.78, horizon * 0.45), 30.0, tint["mote"])
			_draw_hills(horizon, 26.0, 150.0, 2.0, tint["far"])
			_draw_hills(horizon + 34.0, 20.0, 230.0, 5.0, tint["near"])
			_draw_hills(size.y - 60.0, 16.0, 190.0, 7.0, tint["far"].darkened(0.4))
		"deep_archipelago":
			_draw_disc(Vector2(size.x * 0.22, horizon * 0.4), 22.0, tint["mote"])
			for island: Vector3 in [Vector3(0.18, 70, 26), Vector3(0.66, 110, 44),
					Vector3(0.94, 60, 20)]:
				_draw_peak(Vector2(size.x * island.x, horizon), island.y, island.z, tint["far"])
			_draw_waves(horizon, tint["mote"])
		"well":
			_draw_well(horizon, tint)
		"echo":
			_draw_echo(Vector2(size.x / 2.0, horizon * 0.62), tint)
		"titan":
			for i in 4:
				_draw_peak(Vector2(size.x * (0.05 + i * 0.32), horizon), 190.0,
						150.0 + 50.0 * (i % 2), tint["far"])
			for i in 5:
				_draw_peak(Vector2(size.x * i * 0.25, horizon + 24.0), 120.0, 60.0 + 20.0 * (i % 3),
						tint["near"])
		_:
			for i in 9:
				_draw_peak(Vector2(size.x * i / 8.0, horizon + 10.0), 44.0, 70.0 + 24.0 * (i % 3),
						tint["far"] if i % 2 == 0 else tint["near"])
	_draw_motes(tint["mote"])


func _draw_disc(center: Vector2, radius: float, color: Color) -> void:
	draw_circle(center, radius * 1.5, Color(color, 0.05))
	draw_circle(center, radius, Color(color, 0.35))


## A rolling line of `height` pixels drifting by `speed` pixels a second, filled below.
func _draw_hills(base: float, height: float, length: float, speed: float, color: Color) -> void:
	var points := PackedVector2Array()
	for x in range(0, int(size.x) + 12, 12):
		var phase := (x + _time * speed) / length * TAU
		points.append(Vector2(x, base - height * (0.5 + 0.5 * sin(phase))))
	points.append(Vector2(points[-1].x, size.y))
	points.append(Vector2(0, size.y))
	draw_colored_polygon(points, color)


func _draw_peak(foot: Vector2, width: float, height: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-width / 2.0, 0),
			foot + Vector2(-width * 0.08, -height), foot + Vector2(width * 0.1, -height * 0.82),
			foot + Vector2(width / 2.0, 0)]), color)


func _draw_waves(horizon: float, color: Color) -> void:
	var y := horizon + 14.0
	var row := 0
	while y < size.y:
		var shift := fposmod(_time * (3.0 + row % 3) + row * 29.0, 76.0)
		var x := shift - 76.0
		while x < size.x:
			draw_rect(Rect2(x, y, 26.0, 2.0), Color(color, 0.12))
			x += 76.0
		y += 26.0
		row += 1


## The shaft seen from inside: arches closing in, between two walls of stones.
func _draw_well(horizon: float, tint: Dictionary) -> void:
	var center := Vector2(size.x / 2.0, horizon)
	for i in 5:
		draw_arc(center, 70.0 + i * 38.0, PI, TAU, 32, tint["far"].darkened(i * 0.1), 12.0)
	var row := 0
	var y := 0.0
	while y < size.y:
		var offset := 8.0 * (row % 2)
		draw_rect(Rect2(-offset, y, 30.0, 22.0), tint["far"])
		draw_rect(Rect2(size.x - 30.0 + offset, y, 30.0, 22.0), tint["far"])
		y += 25.0
		row += 1


## Rings spreading slowly from the apparition, over a round floor.
func _draw_echo(center: Vector2, tint: Dictionary) -> void:
	for i in 4:
		var share := fposmod(_time / 12.0 + i / 4.0, 1.0)
		draw_arc(center, 24.0 + share * 220.0, 0.0, TAU, 48,
				Color(tint["mote"], 0.14 * (1.0 - share)), 3.0)
	draw_set_transform(Vector2(size.x / 2.0, size.y * 0.74), 0.0, Vector2(1.0, 0.35))
	draw_arc(Vector2.ZERO, 150.0, 0.0, TAU, 48, Color(tint["mote"], 0.12), 4.0)
	draw_set_transform(Vector2.ZERO)


## Sand blows sideways; elsewhere the motes (spray, dust, spirits, embers) rise.
func _draw_motes(color: Color) -> void:
	for mote in _motes:
		var at := Vector2(mote.x, mote.y) * size
		if _place == "amber_dunes":
			at.x = fposmod(at.x + _time * 14.0 * mote.z, size.x)
		else:
			at.y = fposmod(at.y - _time * 8.0 * mote.z, size.y)
			at.x += sin(_time * mote.z + mote.y * TAU) * 6.0
		draw_rect(Rect2(at, Vector2(2, 2)), Color(color, 0.2 + 0.2 * mote.z))
