class_name FightBackdrop
extends Control
## The ground a fight stands on (E10-20), seen from above like the grids and drawn in code like the
## Home backdrop: one ground per place with its own props (`FightProps`) and slow ambient motion. Muted, dark and low in contrast,
## so that the monsters and the numbers stand out (GDD §8). A picture only; seeded, so it always
## looks the same.

## The campaign regions and the modes; any other place is the forest.
const PLACES: Array[String] = ["amber_dunes", "deep_archipelago", "forest_lanterns", "granite_forges",
		"well", "echo", "titan"]
const SCENE_SEED := 291
## The most saturated and brightest a large surface may be.
const MAX_SATURATION := 0.55
const MAX_VALUE := 0.5
## How far the Echo ground takes the color of the day's element.
const ECHO_TINT := 0.3
const MOTES := 18
## What moves in the air (#751).
const MAX_PARTICLES := 24
const BUBBLES := 12
const FIREFLIES := 14
const EMBERS := 20
## Where the stone lanterns of the forest stand (`FightProps`), as shares of the screen.
const LANTERNS: Array[Vector2] = [Vector2(0.06, 0.5), Vector2(0.94, 0.6), Vector2(0.07, 0.88)]
const SPOTS := 64
## The floor tile of each stone place, wider than tall (the 3/4 view): cobbles, slabs, blocks.
const TILES := {"well": Vector2(36, 28), "echo": Vector2(72, 54), "titan": Vector2(60, 44),
		"granite_forges": Vector2(84, 40)}
const VIGNETTE_SIZE := 72.0
const VIGNETTE := Color(0, 0, 0, 0.35)
const FOREST := "forest"
## Per place: the ground, its darker and lighter patches, the small things on it, the mist or foam
## and the motes.
const COLORS := {
	"forest": {"ground": Color("1f2a22"), "shade": Color("18211c"), "light": Color("2b3a2a"),
			"detail": Color("425238"), "mist": Color("324d48"), "mote": Color("7ee0c0")},
	"amber_dunes": {"ground": Color("654a35"), "shade": Color("533c2c"), "light": Color("75583e"),
			"detail": Color("7f6e56"), "mist": Color("7a5c42"), "mote": Color("d9b98a")},
	"deep_archipelago": {"ground": Color("1d4450"), "shade": Color("173845"),
			"light": Color("6b5e45"), "detail": Color("7f7660"), "mist": Color("59767a"),
			"mote": Color("9fd0dc")},
	"forest_lanterns": {"ground": Color("26301f"), "shade": Color("1b2318"),
			"light": Color("35402b"), "detail": Color("5c6b3d"), "mist": Color("4d5b3c"),
			"mote": Color("ffd27a")},
	"granite_forges": {"ground": Color("2f2c2e"), "shade": Color("1c1a1c"),
			"light": Color("3b3739"), "detail": Color("7a4f34"), "mist": Color("4a3a36"),
			"mote": Color("ffa860")},
	"well": {"ground": Color("25232f"), "shade": Color("15141c"), "light": Color("302d3c"),
			"detail": Color("5d5880"), "mist": Color("454058"), "mote": Color("a9a4c8")},
	"echo": {"ground": Color("1d1932"), "shade": Color("100d1e"), "light": Color("28223e"),
			"detail": Color("6c5c80"), "mist": Color("4c4268"), "mote": Color("cfc4ee")},
	"titan": {"ground": Color("34252a"), "shade": Color("1e1418"), "light": Color("422f32"),
			"detail": Color("80533a"), "mist": Color("593a36"), "mote": Color("e0a070")},
}

var _place := FOREST
var _element := ""
var _time := 0.0
var _reduce_motion := false
## x and y as shares of the screen, z a share for the size or the speed.
var _spots: Array[Vector3] = []
var _motes: Array[Vector3] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var rng := Rng.new(SCENE_SEED)
	for i in SPOTS:
		_spots.append(Vector3(rng.next_float(), rng.next_float(), rng.next_float()))
	for i in MAX_PARTICLES:
		_motes.append(Vector3(rng.next_float(), rng.next_float(), rng.float_range(0.4, 1.0)))


func _ready() -> void:
	set_process(not _reduce_motion)


## `place` is one of PLACES, else the forest; `element` tints the Echo.
func set_place(place: String, element := "") -> void:
	_place = place if place in PLACES else FOREST
	_element = element
	queue_redraw()


func get_place() -> String:
	return _place


## The colors drawn now: ground, shade, light, detail, mist, mote.
func colors() -> Dictionary:
	var result: Dictionary = COLORS[_place].duplicate()
	if _place == "echo" and UiPalette.ELEMENTS.has(_element):
		for key: String in result:
			result[key] = muted(result[key].lerp(UiPalette.element(_element), ECHO_TINT))
	return result


static func muted(color: Color) -> Color:
	return Color.from_hsv(color.h, minf(color.s, MAX_SATURATION), minf(color.v, MAX_VALUE))


## The color of the Echo crystals and circle: the element's, muted.
func glow_color() -> Color:
	if UiPalette.ELEMENTS.has(_element):
		return muted(UiPalette.element(_element))
	return colors()["detail"]


## Stops the ambient motion.
func set_reduce_motion(reduce: bool) -> void:
	_reduce_motion = reduce
	set_process(not reduce)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var tint := colors()
	draw_rect(Rect2(Vector2.ZERO, size), tint["ground"])
	match _place:
		"amber_dunes":
			_draw_sand(tint)
		"deep_archipelago":
			_draw_shallows(tint)
		"well", "echo", "titan", "granite_forges":
			_draw_stone_floor(tint)
		_:
			_draw_forest_floor(tint)
	FightProps.draw(self, _place, size, tint, glow_color(), _time)
	if _place in TILES:
		_draw_mist(tint["mist"])
	_draw_particles()
	_draw_vignette()


## Ripples in the sand, with pebbles, bones and dry tufts.
func _draw_sand(tint: Dictionary) -> void:
	_draw_patches(tint["shade"], tint["light"])
	var row := 0
	var y := 14.0
	while y < size.y:
		var x := fposmod(row * 47.0, 90.0) - 90.0
		while x < size.x:
			_draw_ripple(Vector2(x, y), 46.0, 3.0, Color(tint["shade"], 0.8))
			_draw_ripple(Vector2(x, y + 2.0), 46.0, 3.0, Color(tint["light"], 0.7))
			x += 90.0
		y += 30.0
		row += 1
	for spot in _slice(14, 18):
		_draw_stone(spot, tint["shade"], tint["detail"])
	for spot in _slice(32, 3):
		_draw_bone(_at(spot), spot.z * TAU, Color(tint["detail"].lightened(0.15), 0.8))
	for spot in _slice(37, 10):
		_draw_tuft(_at(spot), 8.0, tint["shade"].darkened(0.2))


## Open water: darker channels and moving glints; the banks are props.
func _draw_shallows(tint: Dictionary) -> void:
	_draw_patches(tint["shade"], tint["ground"].lightened(0.08))
	for spot in _slice(24, 34):
		var at := _at(spot)
		at.x += sin(_time * 0.5 + spot.z * TAU) * 7.0
		_draw_ripple(at, 22.0, 2.0, Color(tint["mist"], 0.3))


## Flagstones with a few runes.
func _draw_stone_floor(tint: Dictionary) -> void:
	var rng := Rng.new(SCENE_SEED)
	var tile_size: Vector2 = TILES[_place]
	var row := 0
	var y := 0.0
	while y < size.y:
		var x := -tile_size.x / 2.0 if row % 2 == 1 else 0.0
		while x < size.x:
			var tone: Color = tint["ground"].lerp(tint["light"], rng.next_float())
			var tile := Rect2(Vector2(x, y), tile_size - Vector2(2, 2))
			draw_rect(Rect2(Vector2(x, y), tile_size), tint["shade"])
			draw_rect(tile, tone)
			draw_rect(Rect2(tile.position, Vector2(tile.size.x, 2)), Color(tint["light"], 0.6))
			if _place != "titan" and rng.chance(0.05):
				var glow := 0.45 + 0.2 * sin(_time + rng.next_float() * TAU)
				_draw_rune(tile.get_center(), rng.int_range(0, 2), Color(tint["detail"], glow))
			x += tile_size.x
		y += tile_size.y
		row += 1


func _draw_forest_floor(tint: Dictionary) -> void:
	_draw_patches(tint["shade"], tint["light"])
	for spot in _slice(14, 30):
		_draw_tuft(_at(spot), 5.0 + spot.z * 5.0, Color(tint["detail"], 0.7))
	for spot in _slice(44, 12):
		_draw_stone(spot, tint["shade"], tint["light"].lightened(0.1))


## The spots `from` to `from + count`.
func _slice(from: int, count: int) -> Array[Vector3]:
	return _spots.slice(from, from + count)


func _at(spot: Vector3) -> Vector2:
	return Vector2(spot.x, spot.y) * size


## A disc seen at an angle: `flat` is its height over its width.
func _ellipse(center: Vector2, radius: float, flat: float, color: Color) -> void:
	draw_set_transform(center, 0.0, Vector2(1.0, flat))
	draw_circle(Vector2.ZERO, radius, color)
	draw_set_transform(Vector2.ZERO)


## Large soft patches, so that the ground is not one flat color.
func _draw_patches(dark: Color, light: Color) -> void:
	var patches := _slice(0, 14)
	for i in patches.size():
		_ellipse(_at(patches[i]), 36.0 + patches[i].z * 60.0, 0.5,
				Color(dark if i % 2 == 0 else light, 0.35))


func _draw_ripple(from: Vector2, length: float, height: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 7:
		points.append(from + Vector2(length * i / 6.0, -height * sin(PI * i / 6.0)))
	draw_polyline(points, color, 2.0)


func _draw_stone(spot: Vector3, shadow: Color, top: Color) -> void:
	var radius := 2.0 + spot.z * 3.0
	_ellipse(_at(spot) + Vector2(1, 2), radius, 0.6, shadow)
	_ellipse(_at(spot), radius, 0.6, top)


func _draw_bone(center: Vector2, angle: float, color: Color) -> void:
	var half := Vector2(9, 0).rotated(angle) * Vector2(1.0, 0.6)
	draw_line(center - half, center + half, color, 2.0)
	for end: Vector2 in [center - half, center + half]:
		var side := half.orthogonal().normalized() * 2.0
		draw_circle(end + side, 2.0, color)
		draw_circle(end - side, 2.0, color)


## Blades swaying a little at the tip.
func _draw_tuft(foot: Vector2, height: float, color: Color) -> void:
	var sway := sin(_time * 0.8 + foot.x * 0.1)
	for i in range(-2, 3):
		draw_line(foot + Vector2(i * 1.5, 0),
				foot + Vector2(i * 3.5 + sway, -height * (1.0 - absf(i) * 0.2)), color, 1.0)


## One of three small signs cut in a tile.
func _draw_rune(center: Vector2, sign_index: int, color: Color) -> void:
	draw_set_transform(center, 0.0, Vector2(1.0, 0.75))
	match sign_index:
		0:
			draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, color, 2.0)
			draw_line(Vector2(0, -9), Vector2(0, 9), color, 2.0)
		1:
			draw_polyline(PackedVector2Array([Vector2(0, -10), Vector2(9, 7), Vector2(-9, 7),
					Vector2(0, -10)]), color, 2.0)
		_:
			draw_polyline(PackedVector2Array([Vector2(-8, -8), Vector2(8, -2), Vector2(-8, 3),
					Vector2(8, 9)]), color, 2.0)
	draw_set_transform(Vector2.ZERO)


func _draw_mist(color: Color) -> void:
	for i in 8:
		var spot := _spots[SPOTS - 1 - i]
		var x := 0.0 if i % 2 == 0 else size.x
		var y := (floorf(i / 2.0) + 0.5) / 4.0 * size.y + sin(_time * 0.25 + spot.z * TAU) * 24.0
		for ring in 3:
			_ellipse(Vector2(x, y), 80.0 - ring * 18.0 + spot.z * 20.0, 0.6, Color(color, 0.14))


## What moves in the air of the place at the current time, each {at, size, color, kind} (kind:
## "speck", "streak", "bubble", "ember" or "glow"), `MAX_PARTICLES` at most. The Titan and the Echo keep
## their aura: their mist only.
func particles() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var color: Color = colors()["mote"]
	match _place:
		"titan", "echo":
			pass
		"amber_dunes":
			# Thin sand, blown sideways.
			for i in MAX_PARTICLES:
				var mote := _mote(i)
				var x := fposmod(mote.x * size.x + _time * 14.0 * mote.z, size.x)
				result.append(_particle("streak", Vector2(x, mote.y * size.y), 8.0 + 10.0 * mote.z,
						Color(color.lightened(0.25), 0.3 + 0.2 * mote.z)))
		"deep_archipelago":
			# A few bubbles rising.
			for i in BUBBLES:
				var mote := _mote(i)
				# Two sizes, small ones between big ones.
				result.append(_particle("bubble", _rising(mote, 9.0, 4.0), 2.0 if i % 3 != 0 else 4.5,
						Color(color, 0.35 + 0.15 * mote.z)))
		"forest_lanterns":
			# The lanterns flicker, and fireflies blink as they wander.
			for i in LANTERNS.size():
				var flicker := 0.5 + 0.3 * sin(_time * 2.3 + i * 1.7) + 0.2 * sin(_time * 5.1 + i)
				result.append(_particle("glow", LANTERNS[i] * size, 18.0,
						Color(color, 0.03 + 0.04 * flicker)))
			for i in FIREFLIES:
				var mote := _mote(i)
				var at := mote_at(mote) + Vector2(sin(_time * 0.4 * mote.z + i) * 14.0,
						cos(_time * 0.3 + i * 2.0) * 10.0)
				result.append(_particle("speck", at, 2.0,
						Color(color, 0.12 + 0.28 * absf(sin(_time * 0.7 * mote.z + i)))))
		"granite_forges":
			# Embers going up from the forges.
			for i in EMBERS:
				var mote := _mote(i)
				result.append(_particle("ember", _rising(mote, 16.0, 7.0), 3.0,
						Color(color, 0.4 + 0.2 * absf(sin(_time * 3.0 * mote.z + i)))))
		_:
			for i in MOTES:
				var mote := _mote(i)
				result.append(_particle("speck", _rising(mote, 6.0, 6.0), 2.0,
						Color(color, 0.15 + 0.2 * mote.z)))
	return result


func _mote(index: int) -> Vector3:
	return _motes[index]


func mote_at(mote: Vector3) -> Vector2:
	return Vector2(mote.x, mote.y) * size


## `mote` going up at `speed`, swaying `sway` pixels.
func _rising(mote: Vector3, speed: float, sway: float) -> Vector2:
	var at := mote_at(mote)
	at.y = fposmod(at.y - _time * speed * mote.z, size.y)
	at.x += sin(_time * mote.z + mote.y * TAU) * sway
	return at


static func _particle(kind: String, at: Vector2, reach: float, color: Color) -> Dictionary:
	return {"kind": kind, "at": at, "size": reach, "color": color}


func _draw_particles() -> void:
	# Nothing in the air under the night watch screen.
	if is_inside_tree() and not get_tree().get_nodes_in_group(VeilleScreen.DIMMED_GROUP).is_empty():
		return
	for particle in particles():
		var at: Vector2 = particle["at"]
		var reach: float = particle["size"]
		var color: Color = particle["color"]
		match particle["kind"]:
			"streak":
				draw_rect(Rect2(at, Vector2(reach, 1)), color)
			"bubble":
				draw_arc(at, reach, 0.0, TAU, 10, color, 1.0)
			"glow":
				for ring in 3:
					draw_circle(at, reach * (1.0 - 0.28 * ring), color)
			"ember":
				draw_rect(Rect2(at, Vector2(reach, reach)), color)
				# A short trail under it, where it comes from.
				draw_rect(Rect2(at + Vector2(1, reach), Vector2(1, reach * 2.0)),
						Color(color, color.a * 0.5))
			_:
				draw_rect(Rect2(at, Vector2(reach, reach)), color)


## A light darkening along the four sides.
func _draw_vignette() -> void:
	var outer := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var depth := VIGNETTE_SIZE
	var inner := [Vector2(depth, depth), Vector2(size.x - depth, depth),
			size - Vector2(depth, depth), Vector2(depth, size.y - depth)]
	var clear := Color(VIGNETTE, 0.0)
	for i in 4:
		var next := (i + 1) % 4
		draw_polygon(PackedVector2Array([outer[i], outer[next], inner[next], inner[i]]),
				PackedColorArray([VIGNETTE, VIGNETTE, clear, clear]))
