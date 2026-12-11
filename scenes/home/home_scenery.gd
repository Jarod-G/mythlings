class_name HomeScenery
extends RefCounted
## The ground of Home (E11-2): a haunted forest clearing at twilight, seen at 3/4 from above, with
## a winding path across it: trunks along the top, bushes, roots, mossy rocks, glowing mushrooms,
## lanterns, fireflies and a light mist. Drawn in code; seeded, so it always looks the same.
## Display only.

const SEED := 318
## Height of the middle of the path above the bottom edge: the Play button stays under it.
const PATH_MARGIN := 170.0
const PATH_HALF := 40.0
const WIND := 14.0
## Width of one wind of the path, in pixels.
const WIND_LENGTH := 400.0
const STEP := 12.0

const GRASS := Color("1f2a2c")
const GRASS_SHADE := Color("182024")
const GRASS_LIGHT := Color("2a3a36")
const TUFT := Color("42594a")
const EARTH_EDGE := Color("3a2a2c")
const EARTH := Color("5c4440")
const EARTH_LIGHT := Color("6b5049")
const COBBLE := Color("7a6460")
const SKY := Color("1e1636")
const CANOPY: Array[Color] = [Color("2a2142"), Color("1b1530")]
const TRUNK := Color("181020")
const BARK := Color("2e2034")
const BUSH := Color("223a34")
const BUSH_LIGHT := Color("2e4c40")
const ROCK := Color("4a4a5c")
const MOSS := Color("4f6e48")
const MUSHROOM := Color("7ee0c0")
const MUSHROOM_PINK := Color("e08cc0")
const STEM := Color("cfc4b0")
const LANTERN := Color("f3b45a")
const POST := Color("2a1c20")
const FIREFLY := Color("e8f08a")
const MIST := Color(0.75, 0.7, 0.9, 0.05)
const SHADOW := Color(0, 0, 0, 0.35)
const FIREFLIES := 14
## [x as a share of the width, offset from the top of the trees].
const TRUNKS: Array[Vector2] = [Vector2(0.03, 34), Vector2(0.17, 4), Vector2(0.34, -10),
		Vector2(0.66, -6), Vector2(0.82, 12), Vector2(0.98, 40)]
## [x as a share of the width, side of the path (-1 above, 1 below), distance from its edge].
const BUSHES: Array[Vector3] = [Vector3(0.06, -1, 56), Vector3(0.3, -1, 74),
		Vector3(0.74, -1, 62), Vector3(0.96, -1, 40), Vector3(0.04, 1, 62), Vector3(0.97, 1, 66)]
const ROCKS: Array[Vector3] = [Vector3(0.18, -1, 30), Vector3(0.6, -1, 46),
		Vector3(0.12, 1, 30), Vector3(0.66, 1, 24)]
const MUSHROOMS: Array[Vector3] = [Vector3(0.08, -1, 10), Vector3(0.44, -1, 14),
		Vector3(0.86, -1, 12), Vector3(0.27, 1, 14), Vector3(0.55, 1, 10), Vector3(0.92, 1, 18)]
const LANTERNS: Array[Vector3] = [Vector3(0.24, -1, 10), Vector3(0.52, -1, 8),
		Vector3(0.8, -1, 8)]


## The regions with their own colours of the same clearing; any other keeps the forest. In the
## Granite Forges the trees are basalt pillars, the bushes rubble, the glows embers.
const PLACES := {"granite_forges": {
	"GRASS": Color("26222a"), "GRASS_SHADE": Color("1c1920"), "GRASS_LIGHT": Color("332d34"),
	"TUFT": Color("4a4148"), "EARTH_EDGE": Color("241a1c"), "EARTH": Color("463a3c"),
	"EARTH_LIGHT": Color("564648"), "COBBLE": Color("736468"), "SKY": Color("2a1214"),
	"CANOPY_BACK": Color("3a1a18"), "CANOPY_FRONT": Color("22141a"), "TRUNK": Color("1a161c"),
	"BARK": Color("c2542a"), "BUSH": Color("37323c"), "BUSH_LIGHT": Color("4a4450"),
	"MOSS": Color("6a5a60"), "MUSHROOM": Color("f08a3c"), "MUSHROOM_PINK": Color("f3c25a"),
	"FIREFLY": Color("ff9a4a"), "MIST": Color(0.9, 0.55, 0.4, 0.05)}}

## The colours of the place being drawn, over the forest ones.
static var _tint := {}


## The middle of the path at `x`, in the coordinates of a scene of `size`.
static func path_y(size: Vector2, x: float) -> float:
	return size.y - PATH_MARGIN + sin(x / WIND_LENGTH * TAU + 0.6) * WIND


static func draw(canvas: CanvasItem, size: Vector2, time: float, place := "") -> void:
	_tint = PLACES.get(place, {})
	var rng := Rng.new(SEED)
	canvas.draw_rect(Rect2(Vector2.ZERO, size), _c("GRASS", GRASS))
	for i in 22:
		var at := Vector2(rng.next_float(), rng.next_float()) * size
		_oval(canvas, at, Vector2(30, 14) * rng.float_range(1.0, 2.4),
				Color(_c("GRASS_SHADE", GRASS_SHADE) if i % 2 == 0 else _c("GRASS_LIGHT", GRASS_LIGHT), 0.45))
	for i in 60:
		var foot := Vector2(rng.next_float(), rng.next_float()) * size
		var sway := sin(time * 0.8 + i)
		for blade in range(-1, 2):
			canvas.draw_line(foot + Vector2(blade * 2, 0),
					foot + Vector2(blade * 4 + sway, -7 + absi(blade) * 2), _c("TUFT", TUFT), 1.0)
	_forest_edge(canvas, size, rng, time)
	_path(canvas, size, rng)
	for spot in ROCKS:
		_rock(canvas, _beside(size, spot))
	for spot in BUSHES:
		_bush(canvas, _beside(size, spot), sin(time * 0.6 + spot.x * 9.0))
	for i in MUSHROOMS.size():
		_mushrooms(canvas, _beside(size, MUSHROOMS[i]),
				_c("MUSHROOM", MUSHROOM) if i % 2 == 0 else _c("MUSHROOM_PINK", MUSHROOM_PINK), sin(time * 1.2 + i))
	for i in LANTERNS.size():
		_lantern(canvas, _beside(size, LANTERNS[i]), sin(time * 2.0 + i * 2.0))
	for i in 5:
		var span := size.x + 200.0
		var x := fposmod(i * 131.0 + time * (4.0 + i), span) - 100.0
		var y := path_y(size, x) + (i - 2) * 38.0
		_oval(canvas, Vector2(x, y), Vector2(90, 14), _c("MIST", MIST))
	for i in FIREFLIES:
		var home := Vector2(rng.next_float(), rng.float_range(0.25, 0.9)) * size
		var at := home + Vector2(sin(time * 0.4 + i) * 14.0, cos(time * 0.55 + i * 2.0) * 10.0)
		var glow := 0.5 + 0.5 * sin(time * 1.7 + i * 1.3)
		canvas.draw_circle(at, 5.0, Color(_c("FIREFLY", FIREFLY), 0.12 * glow))
		canvas.draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)),
				Color(_c("FIREFLY", FIREFLY), 0.35 + 0.6 * glow))


## The colour `name` of the place drawn, else the forest one.
static func _c(name: String, forest: Color) -> Color:
	return _tint.get(name, forest)


## The soft shadow under a unit standing at `feet`.
static func draw_shadow(canvas: CanvasItem, feet: Vector2, radius: float) -> void:
	_oval(canvas, feet, Vector2(radius, radius * 0.35), SHADOW)


static func _beside(size: Vector2, spot: Vector3) -> Vector2:
	var x := spot.x * size.x
	return Vector2(x, path_y(size, x) + spot.y * (PATH_HALF + spot.z))


static func _oval(canvas: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, radii.y / radii.x))
	canvas.draw_circle(Vector2.ZERO, radii.x, color)
	canvas.draw_set_transform(Vector2.ZERO)


## The dark trees closing the clearing at the top, their roots reaching onto the grass.
static func _forest_edge(canvas: CanvasItem, size: Vector2, rng: Rng, time: float) -> void:
	var edge := size.y * 0.36
	canvas.draw_rect(Rect2(0, 0, size.x, edge - 40.0), _c("SKY", SKY))
	for layer in CANOPY.size():
		for i in 9:
			var x := (i + rng.next_float() * 0.6) / 8.0 * size.x
			var y := edge - 76.0 + layer * 24.0 + rng.float_range(-14.0, 10.0)
			canvas.draw_circle(Vector2(x + sin(time * 0.3 + i) * 2.0, y),
					rng.float_range(30.0, 46.0),
					_c("CANOPY_BACK" if layer == 0 else "CANOPY_FRONT", CANOPY[layer]))
	for spot in TRUNKS:
		var foot := Vector2(spot.x * size.x, edge + spot.y)
		_oval(canvas, foot, Vector2(26, 8), SHADOW)
		canvas.draw_colored_polygon(PackedVector2Array([foot + Vector2(-9, -96),
				foot + Vector2(9, -96), foot + Vector2(11, -8), foot + Vector2(22, 3),
				foot + Vector2(6, 0), foot + Vector2(1, 8), foot + Vector2(-7, 0),
				foot + Vector2(-23, 4), foot + Vector2(-11, -8)]), _c("TRUNK", TRUNK))
		canvas.draw_line(foot + Vector2(-4, -70), foot + Vector2(-4, -12), _c("BARK", BARK), 3.0)
		canvas.draw_line(foot + Vector2(4, -50), foot + Vector2(5, -22), _c("BARK", BARK), 2.0)


static func _path(canvas: CanvasItem, size: Vector2, rng: Rng) -> void:
	for band: Array in [[PATH_HALF + 6.0, _c("EARTH_EDGE", EARTH_EDGE)], [PATH_HALF, _c("EARTH", EARTH)],
			[PATH_HALF * 0.55, _c("EARTH_LIGHT", EARTH_LIGHT)]]:
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		var x := -STEP
		while x <= size.x + STEP:
			var y := path_y(size, x)
			var ragged := sin(x * 0.21 + band[0]) * 3.0
			top.append(Vector2(x, y - band[0] + ragged))
			bottom.append(Vector2(x, y + band[0] + ragged))
			x += STEP
		bottom.reverse()
		top.append_array(bottom)
		canvas.draw_colored_polygon(top, band[1])
	for i in 46:
		var x := rng.next_float() * size.x
		var y := path_y(size, x) + rng.float_range(-PATH_HALF + 6.0, PATH_HALF - 6.0)
		var radius := rng.float_range(2.5, 6.0)
		_oval(canvas, Vector2(x, y + 1.5), Vector2(radius, radius * 0.6), _c("EARTH_EDGE", EARTH_EDGE))
		_oval(canvas, Vector2(x, y), Vector2(radius, radius * 0.6), _c("COBBLE", COBBLE).darkened(0.1))


static func _rock(canvas: CanvasItem, at: Vector2) -> void:
	_oval(canvas, at + Vector2(2, 8), Vector2(20, 6), SHADOW)
	_oval(canvas, at, Vector2(17, 11), ROCK)
	_oval(canvas, at + Vector2(10, 4), Vector2(9, 6), ROCK.darkened(0.12))
	_oval(canvas, at + Vector2(-3, -6), Vector2(12, 5), _c("MOSS", MOSS))


static func _bush(canvas: CanvasItem, at: Vector2, sway: float) -> void:
	_oval(canvas, at + Vector2(0, 12), Vector2(30, 8), SHADOW)
	for blob: Vector3 in [Vector3(-16, 2, 13), Vector3(15, 3, 12), Vector3(0, -6, 17)]:
		var center := at + Vector2(blob.x + sway, blob.y)
		canvas.draw_circle(center, blob.z, _c("BUSH", BUSH))
		canvas.draw_circle(center + Vector2(-3, -4), blob.z * 0.55, _c("BUSH_LIGHT", BUSH_LIGHT))


## Two round caps glowing softly.
static func _mushrooms(canvas: CanvasItem, at: Vector2, color: Color, breath: float) -> void:
	_oval(canvas, at, Vector2(22, 12), Color(color, 0.1 + 0.04 * breath))
	for cap: Vector3 in [Vector3(-4, -7, 6), Vector3(7, -3, 4)]:
		var top := at + Vector2(cap.x, cap.y)
		canvas.draw_rect(Rect2(top + Vector2(-1.5, 0), Vector2(3, -cap.y)), STEM)
		canvas.draw_set_transform(top, 0.0, Vector2(1.0, 0.75))
		canvas.draw_circle(Vector2.ZERO, cap.z, color)
		canvas.draw_set_transform(Vector2.ZERO)
		canvas.draw_rect(Rect2(top + Vector2(-2, -3), Vector2(2, 2)), Color.WHITE)


## A little lantern on its post, flickering.
static func _lantern(canvas: CanvasItem, at: Vector2, flicker: float) -> void:
	_oval(canvas, at, Vector2(9, 3), SHADOW)
	canvas.draw_rect(Rect2(at + Vector2(-1.5, -22), Vector2(3, 22)), POST)
	var light := at + Vector2(0, -28)
	canvas.draw_circle(light, 20.0 + flicker, Color(LANTERN, 0.1))
	canvas.draw_circle(light, 11.0, Color(LANTERN, 0.18))
	canvas.draw_rect(Rect2(light - Vector2(5, 6), Vector2(10, 12)), POST)
	canvas.draw_rect(Rect2(light - Vector2(3, 4), Vector2(6, 8)), LANTERN)
	canvas.draw_rect(Rect2(light + Vector2(-6, -9), Vector2(12, 3)), POST)
