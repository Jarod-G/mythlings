class_name FightProps
extends RefCounted
## The objects that tell the fight grounds apart (E10-20): where each one stands and how it is
## drawn, seen at 3/4 from above. They keep to the sides and the middle band, between the unit
## columns. Muted like the ground. Display only.

## Place -> [id, x, y, scale]; x and y are shares of the screen, a negative scale mirrors.
const LAYOUT := {
	"amber_dunes": [
		["cracked_earth", 0.5, 0.57, 1.3], ["cracked_earth", 0.9, 0.91, 0.8],
		["skull", 0.8, 0.54, 1.0], ["ruin", 0.07, 0.5, 1.0], ["ruin", 0.95, 0.27, -0.8],
		["cactus", 0.06, 0.2, 1.0], ["cactus", 0.95, 0.73, -0.8], ["palm", 0.06, 0.93, 1.0],
	],
	"deep_archipelago": [
		["sandbank", 0.02, 0.5, 1.1], ["sandbank", 0.98, 0.17, -0.9],
		["sandbank", 0.55, 0.57, 0.7], ["sandbank", 0.99, 0.9, -1.0],
		["wreck", 0.94, 0.52, 1.0], ["driftwood", 0.2, 0.62, 1.0],
		["driftwood", 0.06, 0.91, -0.7], ["rock", 0.05, 0.22, 1.0], ["rock", 0.95, 0.74, 0.8],
		["coral", 0.05, 0.69, 1.0], ["coral", 0.95, 0.31, -1.0], ["coral", 0.42, 0.51, 0.7],
	],
	"forest_lanterns": [
		["torii", 0.93, 0.5, 0.9], ["stone_lantern", 0.06, 0.52, 1.0],
		["stone_lantern", 0.94, 0.62, -1.0], ["stone_lantern", 0.07, 0.9, 0.8],
		["bamboo", 0.05, 0.24, 1.0], ["bamboo", 0.95, 0.2, -0.9], ["bamboo", 0.07, 0.72, -0.8],
		["bamboo", 0.95, 0.9, 0.8], ["paper_lanterns", 0.05, 0.0, 1.0],
		["paper_lanterns", 0.95, 0.0, -1.0],
	],
	"granite_forges": [
		["lava_vein", 0.0, 0.5, 1.0], ["lava_vein", 1.0, 0.78, -0.9], ["anvil", 0.92, 0.53, -1.0],
		["brazier", 0.07, 0.24, 1.0], ["brazier", 0.93, 0.2, -1.0], ["brazier", 0.06, 0.86, 0.9],
		["runestone", 0.07, 0.6, 1.0], ["runestone", 0.94, 0.9, -0.9],
	],
	"well": [
		["well_rim", 0.5, 0.56, 1.0], ["chain", 0.05, 0.0, 1.0], ["chain", 0.95, 0.0, -0.8],
		["rubble", 0.07, 0.52, 1.0], ["rubble", 0.94, 0.88, -0.9], ["rubble", 0.93, 0.2, 0.7],
		["candles", 0.91, 0.55, 1.0], ["candles", 0.06, 0.74, -1.0], ["candles", 0.06, 0.27, 0.8],
	],
	"echo": [
		["runic_circle", 0.5, 0.55, 1.0], ["crystal", 0.07, 0.24, 1.0],
		["crystal", 0.93, 0.19, -0.8], ["crystal", 0.07, 0.53, -1.2], ["crystal", 0.93, 0.57, 1.1],
		["crystal", 0.06, 0.82, 0.8], ["crystal", 0.94, 0.86, -1.0],
	],
	"titan": [
		["glyph", 0.5, 0.55, 1.0], ["ash_crack", 0.0, 0.43, 1.0], ["ash_crack", 1.0, 0.64, -1.1],
		["ash_crack", 0.0, 0.88, 0.8], ["ash_crack", 1.0, 0.2, -0.8],
		["pillar", 0.06, 0.28, 1.0], ["pillar", 0.94, 0.45, -1.1], ["pillar", 0.07, 0.62, 0.9],
		["fallen_pillar", 0.92, 0.92, 1.0],
	],
}
## Drawn in the middle of the floor, under the units that stand there.
const CENTRE_PROPS: Array[String] = ["well_rim", "runic_circle", "glyph", "cracked_earth"]

const BONE := Color("7f735c")
const STONE := Color("6e5a48")
const CACTUS := Color("47573a")
const WOOD := Color("4a3527")
const ROCK := Color("454c55")
const CORAL := Color("7a4c4a")
const SAND := Color("6b5e45")
const IRON := Color("565366")
const WAX := Color("7d7360")
const FLAME := Color("80603a")
const BASALT := Color("4a3a3c")
const EMBER := Color("80482e")
const TORII := Color("7a3a34")
const MOSSY_STONE := Color("5d6a55")
const BAMBOO := Color("56703f")
const PAPER := Color("a8885a")
const SHADOW := Color(0, 0, 0, 0.3)


## The ids drawn in `place`, none in the forest.
static func ids(place: String) -> Array[String]:
	var result: Array[String] = []
	for prop: Array in LAYOUT.get(place, []):
		if not result.has(prop[0]):
			result.append(prop[0])
	return result


## Draws the props of `place` on `canvas`; `tint` are the ground colors, `glow` the Echo color.
static func draw(canvas: CanvasItem, place: String, size: Vector2, tint: Dictionary,
		glow: Color, time: float) -> void:
	for prop: Array in LAYOUT.get(place, []):
		var at := Vector2(prop[1], prop[2]) * size
		var scale: float = prop[3]
		canvas.draw_set_transform(at, 0.0, Vector2(scale, absf(scale)))
		match prop[0]:
			"cracked_earth":
				_cracked_earth(canvas, tint)
			"skull":
				_skull(canvas, tint)
			"ruin":
				_ruin(canvas, tint)
			"cactus":
				_cactus(canvas)
			"palm":
				_palm(canvas, time)
			"sandbank":
				_sandbank(canvas, tint, time)
			"wreck":
				_wreck(canvas, tint)
			"driftwood":
				_driftwood(canvas)
			"rock":
				_rock(canvas, tint, time)
			"coral":
				_coral(canvas)
			"torii":
				_torii(canvas, tint)
			"stone_lantern":
				_stone_lantern(canvas, time + at.y * 0.03)
			"bamboo":
				_bamboo(canvas, time + at.x * 0.02)
			"paper_lanterns":
				_paper_lanterns(canvas, size.y * 0.16, time + at.x * 0.02)
			"well_rim":
				_well_rim(canvas, tint)
			"chain":
				_chain(canvas, size.y * 0.4, time)
			"rubble":
				_rubble(canvas, tint)
			"candles":
				_candles(canvas, time)
			"runic_circle":
				_runic_circle(canvas, glow, time)
			"crystal":
				_crystal(canvas, glow, time + at.x * 0.05 + at.y * 0.02)
			"glyph":
				_glyph(canvas, tint, time)
			"ash_crack", "lava_vein":
				_ash_crack(canvas, tint, time + at.y * 0.02)
			"pillar":
				_pillar(canvas, tint)
			"fallen_pillar":
				_fallen_pillar(canvas, tint)
			"anvil":
				_anvil(canvas, tint)
			"brazier":
				_brazier(canvas, time + at.y * 0.03)
			"runestone":
				_runestone(canvas, tint, time + at.x * 0.02)
	canvas.draw_set_transform(Vector2.ZERO)


static func _oval(canvas: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	canvas.draw_colored_polygon(_ring(center, radii, 24), color)


## `count` points of an ellipse, the first one repeated at the end when `closed`.
static func _ring(center: Vector2, radii: Vector2, count: int, closed := false) \
		-> PackedVector2Array:
	var points := PackedVector2Array()
	for i in count + (1 if closed else 0):
		points.append(center + Vector2(cos(TAU * i / count), sin(TAU * i / count)) * radii)
	return points


static func _shape(canvas: CanvasItem, coords: Array, color: Color) -> void:
	canvas.draw_colored_polygon(_points(coords), color)


static func _line(canvas: CanvasItem, coords: Array, color: Color, width: float) -> void:
	canvas.draw_polyline(_points(coords), color, width)


## [x, y, x, y, …] as points.
static func _points(coords: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	return points


static func _cracked_earth(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2.ZERO, Vector2(58, 28), Color(tint["light"], 0.5))
	var crack := Color(tint["shade"].darkened(0.25), 0.9)
	for line: Array in [[-50, -4, -30, 2, -14, -8, 6, -3, 24, -14, 38, -10],
			[-14, -8, -20, -22], [6, -3, 10, 10, 28, 14, 36, 24], [10, 10, -8, 14, -16, 24],
			[-30, 2, -34, 15, -48, 14], [28, 14, 52, 6]]:
		_line(canvas, line, crack, 2.0)


## A horned beast long dead, half in the sand.
static func _skull(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(0, 14), Vector2(36, 11), SHADOW)
	for side in [-1, 1]:
		_line(canvas, [side * 14, -10, side * 30, -16, side * 36, -28], BONE, 5.0)
		_line(canvas, [side * 36, -28, side * 33, -34], BONE, 2.0)
	_oval(canvas, Vector2(0, -6), Vector2(19, 15), BONE)
	_shape(canvas, [-10, 4, 10, 4, 7, 18, -7, 18], BONE.darkened(0.08))
	var hole: Color = tint["shade"].darkened(0.4)
	for side in [-1, 1]:
		_oval(canvas, Vector2(side * 8, -5), Vector2(5, 4), hole)
		_oval(canvas, Vector2(side * 3, 10), Vector2(1.5, 3), hole)
	_oval(canvas, Vector2(4, 19), Vector2(24, 6), tint["ground"])


## Broken columns and a block sinking in the sand.
static func _ruin(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(6, 16), Vector2(34, 10), SHADOW)
	_shape(canvas, [-18, 14, -18, -34, -10, -28, -4, -38, 2, -30, 2, 14], STONE)
	canvas.draw_rect(Rect2(-13, -26, 3, 40), STONE.darkened(0.2))
	canvas.draw_rect(Rect2(-5, -28, 3, 42), STONE.darkened(0.2))
	_shape(canvas, [8, 14, 8, -8, 16, -14, 22, -6, 22, 14], STONE.darkened(0.1))
	_shape(canvas, [16, 14, 24, 2, 36, 8, 30, 18], STONE.lightened(0.05))
	_oval(canvas, Vector2(-8, 16), Vector2(24, 6), tint["light"])
	_oval(canvas, Vector2(18, 18), Vector2(22, 5), tint["ground"])


static func _cactus(canvas: CanvasItem) -> void:
	_oval(canvas, Vector2(8, 18), Vector2(20, 6), SHADOW)
	_line(canvas, [0, 18, 0, -26], CACTUS, 10.0)
	_line(canvas, [0, 0, -13, 0, -13, -14], CACTUS, 7.0)
	_line(canvas, [0, -9, 13, -9, 13, -22], CACTUS, 7.0)
	for tip: Vector2 in [Vector2(0, -26), Vector2(-13, -14), Vector2(13, -22)]:
		canvas.draw_circle(tip, 5.0 if tip.x == 0.0 else 3.5, CACTUS)
	_line(canvas, [-2, 16, -2, -24], CACTUS.lightened(0.12), 1.0)


## A dry palm leaning over, its leaves moving a little.
static func _palm(canvas: CanvasItem, time: float) -> void:
	_oval(canvas, Vector2(10, 16), Vector2(26, 7), SHADOW)
	_line(canvas, [-4, 16, 0, -4, 7, -22, 16, -36], WOOD, 6.0)
	var top := Vector2(16, -36)
	for i in 6:
		var angle := TAU * i / 6.0 + 0.3
		var reach := Vector2(cos(angle), sin(angle) * 0.7) * 26.0
		var sway := Vector2(sin(time * 0.6 + i) * 1.5, 0)
		canvas.draw_polyline(PackedVector2Array([top, top + reach * 0.6 + Vector2(0, -5),
				top + reach + sway + Vector2(0, 5)]), BONE.darkened(0.15), 3.0)


## An uneven bank of sand in the water, foam breathing around it.
static func _sandbank(canvas: CanvasItem, tint: Dictionary, time: float) -> void:
	var swell := sin(time * 0.7) * 2.0
	var blobs := [[-14, -6, 40, 22], [22, 6, 34, 17], [-4, 16, 30, 14]]
	for ring: Array in [[9.0 + swell, Color(tint["mist"], 0.35)], [4.0, Color(SAND, 0.55)],
			[0.0, SAND]]:
		for blob: Array in blobs:
			_oval(canvas, Vector2(blob[0], blob[1]),
					Vector2(blob[2] + ring[0], blob[3] + ring[0] * 0.6), ring[1])
	for shell: Vector2 in [Vector2(-24, -8), Vector2(10, 10), Vector2(30, 2)]:
		canvas.draw_arc(shell, 3.5, PI, TAU, 8, tint["detail"], 2.0)


## The ribs and the broken mast of a wreck.
static func _wreck(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(0, 14), Vector2(38, 14), SHADOW)
	_shape(canvas, [-30, 2, -16, 18, 24, 18, 36, -2, 18, 6, -10, 6], WOOD)
	for i in 5:
		var x := -20.0 + i * 11.0
		_line(canvas, [x, 8, x - 4, -8 - (i % 2) * 8, x, -16 - (i % 2) * 8], WOOD.lightened(0.1), 3.0)
	_line(canvas, [6, 8, -8, -46], WOOD, 4.0)
	_shape(canvas, [-7, -42, -28, -30, -20, -26, -24, -18, -2, -24], Color(BONE, 0.7))
	_line(canvas, [-36, 20, -10, 22, 12, 19, 38, 21], Color(tint["mist"], 0.6), 2.0)


static func _driftwood(canvas: CanvasItem) -> void:
	_line(canvas, [-24, 6, -4, 2, 22, -6], SHADOW, 8.0)
	_line(canvas, [-26, 2, -6, -2, 20, -10], WOOD.lightened(0.15), 7.0)
	_line(canvas, [-6, -2, 0, -14, 8, -17], WOOD.lightened(0.15), 3.0)
	_line(canvas, [8, -6, 16, 4], WOOD.lightened(0.15), 3.0)
	canvas.draw_circle(Vector2(-26, 2), 3.0, SAND)


static func _rock(canvas: CanvasItem, tint: Dictionary, time: float) -> void:
	canvas.draw_polyline(_ring(Vector2(0, 8), Vector2(28 + sin(time * 0.7) * 2.0, 12), 20, true),
			Color(tint["mist"], 0.5), 2.0)
	_shape(canvas, [-22, 8, -18, -8, -6, -20, 6, -8, 4, 12, -10, 14], ROCK)
	_shape(canvas, [-18, -8, -6, -20, -4, -4], ROCK.lightened(0.12))
	_shape(canvas, [4, 12, 8, -2, 18, -6, 24, 8, 14, 13], ROCK.darkened(0.1))


static func _coral(canvas: CanvasItem) -> void:
	for branch: Array in [[0, 12, -2, -4, -12, -12, -14, -22], [-2, -4, 4, -16, 2, -24],
			[0, 12, 10, 0, 18, -6, 19, -15], [10, 0, 10, -10], [-12, -12, -20, -14]]:
		_line(canvas, branch, CORAL, 4.0)
		canvas.draw_circle(Vector2(branch[-2], branch[-1]), 2.5, CORAL.lightened(0.1))


## A shrine gate, two posts and two beams, in worn red.
static func _torii(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(4, 24), Vector2(34, 9), SHADOW)
	for x: float in [-20.0, 16.0]:
		canvas.draw_rect(Rect2(x, -34, 7, 58), TORII)
		canvas.draw_rect(Rect2(x - 2, 20, 11, 5), tint["shade"])
	canvas.draw_rect(Rect2(-30, -38, 66, 7), TORII.darkened(0.15))
	canvas.draw_rect(Rect2(-24, -24, 54, 5), TORII)
	canvas.draw_rect(Rect2(-30, -38, 66, 2), TORII.lightened(0.15))


## A stone lantern: slab, post, lamp box with a small breathing glow, cap.
static func _stone_lantern(canvas: CanvasItem, time: float) -> void:
	var breath := sin(time * 1.4) * 0.5 + 0.5
	_oval(canvas, Vector2(4, 18), Vector2(20, 7), SHADOW)
	canvas.draw_rect(Rect2(-12, 12, 24, 6), MOSSY_STONE.darkened(0.15))
	canvas.draw_rect(Rect2(-4, -4, 8, 16), MOSSY_STONE)
	_oval(canvas, Vector2(0, -14), Vector2(17, 14), Color(FLAME, 0.1 + 0.07 * breath))
	canvas.draw_rect(Rect2(-9, -22, 18, 18), MOSSY_STONE.lightened(0.05))
	canvas.draw_rect(Rect2(-5, -18, 10, 10), Color(FLAME, 0.7 + 0.2 * breath))
	_shape(canvas, [-14, -22, 0, -34, 14, -22], MOSSY_STONE.darkened(0.1))
	canvas.draw_rect(Rect2(-9, -22, 3, 14), MOSSY_STONE.lightened(0.12))


## A clump of bamboo with its joints, swaying a little.
static func _bamboo(canvas: CanvasItem, time: float) -> void:
	_oval(canvas, Vector2(2, 18), Vector2(24, 8), SHADOW)
	for stalk: Array in [[-10, 62], [0, 78], [10, 54]]:
		var x: float = stalk[0]
		var height: float = stalk[1]
		var sway := sin(time * 0.8 + x) * 1.5
		canvas.draw_line(Vector2(x, 16), Vector2(x + sway, 16 - height), BAMBOO, 5.0)
		for joint in range(1, 4):
			var y := 16.0 - height * joint / 4.0
			canvas.draw_line(Vector2(x - 3 + sway * joint / 4.0, y),
					Vector2(x + 3 + sway * joint / 4.0, y), BAMBOO.darkened(0.3), 2.0)
		_shape(canvas, [x + sway, 16 - height, x + sway + 11, 12 - height, x + sway + 4,
				20 - height], BAMBOO.lightened(0.1))


## Paper lanterns hung from a cord along the top edge, glowing softly.
static func _paper_lanterns(canvas: CanvasItem, length: float, time: float) -> void:
	canvas.draw_line(Vector2.ZERO, Vector2(46, 8), WOOD, 2.0)
	for i in 3:
		var at := Vector2(10.0 + i * 16.0, 4.0 + i * 3.0 + length * (0.5 + 0.2 * i))
		var sway := sin(time * 1.1 + i * 1.7) * 2.0
		canvas.draw_line(Vector2(at.x, 4.0 + i * 3.0), Vector2(at.x + sway, at.y - 9), WOOD, 1.0)
		_oval(canvas, Vector2(at.x + sway, at.y), Vector2(15, 14),
				Color(FLAME, 0.08 + 0.05 * (sin(time * 1.6 + i) * 0.5 + 0.5)))
		_oval(canvas, Vector2(at.x + sway, at.y), Vector2(6, 8), PAPER)
		canvas.draw_rect(Rect2(at.x + sway - 4, at.y - 9, 8, 2), WOOD)


## The mouth of the shaft: a ring of stones around the dark.
static func _well_rim(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(0, 8), Vector2(86, 52), SHADOW)
	_oval(canvas, Vector2.ZERO, Vector2(80, 48), tint["light"].lightened(0.08))
	_oval(canvas, Vector2.ZERO, Vector2(62, 36), tint["shade"])
	for step in 3:
		_oval(canvas, Vector2(0, 3 + step * 4), Vector2(54 - step * 12, 29 - step * 7),
				Color(0, 0, 0, 0.35))
	var outer := _ring(Vector2.ZERO, Vector2(80, 48), 14)
	var inner := _ring(Vector2.ZERO, Vector2(62, 36), 14)
	for i in 14:
		canvas.draw_line(inner[i], outer[i], tint["shade"], 2.0)


## Links hanging from above down a wall, swinging slowly.
static func _chain(canvas: CanvasItem, length: float, time: float) -> void:
	var count := int(length / 9.0)
	for i in count:
		var sway := sin(time * 0.5) * 4.0 * i / count
		var link := Vector2(sway, i * 9.0)
		var radii := Vector2(4, 7) if i % 2 == 0 else Vector2(1.5, 7)
		canvas.draw_polyline(_ring(link, radii, 10, true), IRON, 2.0)
	canvas.draw_arc(Vector2(sin(time * 0.5) * 4.0, count * 9.0 + 5.0), 7.0, -0.4, PI + 0.4, 10,
			IRON, 3.0)


static func _rubble(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(0, 8), Vector2(28, 9), SHADOW)
	var stone: Color = tint["light"].lightened(0.15)
	_shape(canvas, [-26, 8, -22, -6, -10, -10, -4, 6, -14, 11], stone)
	_shape(canvas, [-8, 10, 0, -4, 14, -2, 16, 12], stone.darkened(0.15))
	_shape(canvas, [14, 6, 22, -3, 28, 5, 22, 10], stone.darkened(0.05))
	_shape(canvas, [-12, -8, -6, -18, 4, -12, -2, -4], stone.darkened(0.25))


## Three candles with a soft light breathing around the flames.
static func _candles(canvas: CanvasItem, time: float) -> void:
	_oval(canvas, Vector2(0, 8), Vector2(20, 7), SHADOW)
	for candle: Array in [[-10, 14], [0, 22], [10, 10]]:
		var x: float = candle[0]
		var top: float = 8.0 - candle[1]
		var breath := sin(time * 1.5 + x) * 0.5 + 0.5
		_oval(canvas, Vector2(x, top - 5), Vector2(13, 11),
				Color(FLAME, 0.1 + 0.05 * breath))
		canvas.draw_rect(Rect2(x - 3, top, 6, candle[1]), WAX)
		_shape(canvas, [x - 2.5, top - 2, x, top - 9, x + 2.5, top - 2, x, top], FLAME)


## Two rings of signs on the floor, turning very slowly.
static func _runic_circle(canvas: CanvasItem, glow: Color, time: float) -> void:
	var color := Color(glow.lightened(0.15), 0.7)
	for radius: float in [110.0, 88.0, 34.0]:
		canvas.draw_polyline(_ring(Vector2.ZERO, Vector2(radius, radius * 0.55), 48, true), color,
				2.0)
	for i in 10:
		var angle := TAU * i / 10.0 + time * 0.05
		var at := Vector2(cos(angle), sin(angle) * 0.55) * 99.0
		var size := 5.0
		if i % 2 == 0:
			canvas.draw_polyline(PackedVector2Array([at + Vector2(0, -size), at + Vector2(size, 3),
					at + Vector2(-size, 3), at + Vector2(0, -size)]), color, 2.0)
		else:
			canvas.draw_line(at - Vector2(size, 3), at + Vector2(size, 3), color, 2.0)
			canvas.draw_line(at - Vector2(0, size), at + Vector2(0, size), color, 2.0)
	var star := _ring(Vector2.ZERO, Vector2(88, 48), 6)
	for i in 6:
		canvas.draw_line(star[i], star[(i + 2) % 6], Color(glow.lightened(0.15), 0.4), 2.0)


## A crystal floating over its shadow.
static func _crystal(canvas: CanvasItem, glow: Color, time: float) -> void:
	var lift := sin(time * 0.8) * 4.0
	_oval(canvas, Vector2(0, 22), Vector2(14 - lift, 5), SHADOW)
	_oval(canvas, Vector2(0, -8 + lift), Vector2(22, 30), Color(glow, 0.2))
	_shape(canvas, [0, -32 + lift, 10, -14 + lift, 0, 12 + lift, -10, -14 + lift], glow.lightened(0.15))
	_shape(canvas, [0, -32 + lift, 0, 12 + lift, -10, -14 + lift], glow.darkened(0.1))
	_shape(canvas, [14, -4 - lift, 19, 4 - lift, 14, 14 - lift, 9, 4 - lift], glow)


## The Titan's mark, carved wide in the floor.
static func _glyph(canvas: CanvasItem, tint: Dictionary, time: float) -> void:
	var cut: Color = tint["shade"].darkened(0.2)
	var light := Color(EMBER, 0.55 + 0.2 * sin(time * 0.6))
	for width: Array in [[9.0, cut], [2.0, light]]:
		canvas.draw_polyline(_ring(Vector2.ZERO, Vector2(120, 66), 8, true), width[1], width[0])
		_line(canvas, [-70, 30, 0, -48, 70, 30, -70, 30], width[1], width[0])
		_line(canvas, [-34, -8, 0, 20, 34, -8], width[1], width[0])
		_line(canvas, [0, 20, 0, 48], width[1], width[0])


## A branching split reaching in from an edge, hot ash at the bottom.
static func _ash_crack(canvas: CanvasItem, tint: Dictionary, time: float) -> void:
	var heat := 0.65 + 0.25 * sin(time * 0.9)
	var lines := [[0, 0, 16, -6, 24, 5, 42, 2, 52, 14, 72, 12], [24, 5, 30, 22, 44, 28],
			[16, -6, 22, -22, 36, -30]]
	for line: Array in lines:
		_line(canvas, line, Color(EMBER, 0.3 * heat), 13.0)
		_line(canvas, line, tint["shade"].darkened(0.3), 6.0)
		_line(canvas, line, Color(EMBER.lightened(0.1), heat), 2.0)


## A standing stump of a pillar.
static func _pillar(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(8, 22), Vector2(26, 9), SHADOW)
	_oval(canvas, Vector2(0, 20), Vector2(19, 8), BASALT.darkened(0.2))
	_shape(canvas, [-15, 20, -15, -26, -8, -20, -1, -34, 6, -24, 15, -30, 15, 20], BASALT)
	for x: float in [-8.0, 1.0, 9.0]:
		canvas.draw_line(Vector2(x, -18), Vector2(x, 20), tint["shade"], 2.0)
	canvas.draw_line(Vector2(-14, -22), Vector2(-14, 19), BASALT.lightened(0.15), 2.0)
	_shape(canvas, [14, 24, 20, 14, 28, 20, 22, 28], BASALT.darkened(0.1))


static func _fallen_pillar(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(0, 14), Vector2(48, 10), SHADOW)
	for drum: Array in [[-38, 6], [-8, 0], [22, -7]]:
		var at := Vector2(drum[0], drum[1])
		_shape(canvas, [at.x, at.y - 10, at.x + 24, at.y - 15, at.x + 24, at.y + 7, at.x,
				at.y + 12], BASALT)
		_oval(canvas, at + Vector2(0, 1), Vector2(6, 11), BASALT.lightened(0.15))
		_oval(canvas, at + Vector2(0, 1), Vector2(2, 5), tint["shade"])


## A dwarf anvil on its block, a hammer leaning on it.
static func _anvil(canvas: CanvasItem, tint: Dictionary) -> void:
	_oval(canvas, Vector2(4, 18), Vector2(28, 8), SHADOW)
	canvas.draw_rect(Rect2(-12, 2, 24, 16), WOOD)
	canvas.draw_line(Vector2(-12, 2), Vector2(12, 2), WOOD.lightened(0.15), 2.0)
	_shape(canvas, [-8, 2, -6, -6, 6, -6, 8, 2], IRON.darkened(0.2))
	_shape(canvas, [-24, -14, 18, -14, 22, -8, -2, -6, -16, -8], IRON)
	canvas.draw_line(Vector2(-22, -14), Vector2(18, -14), IRON.lightened(0.25), 2.0)
	canvas.draw_line(Vector2(18, 16), Vector2(28, -4), WOOD, 3.0)
	canvas.draw_rect(Rect2(23, -10, 10, 7), tint["shade"].lightened(0.15))


## An iron basket of coals, the fire breathing.
static func _brazier(canvas: CanvasItem, time: float) -> void:
	var breath := sin(time * 1.7) * 0.5 + 0.5
	_oval(canvas, Vector2(0, 20), Vector2(16, 6), SHADOW)
	_oval(canvas, Vector2(0, -16), Vector2(24, 20), Color(FLAME, 0.1 + 0.06 * breath))
	for x: float in [-9.0, 9.0]:
		canvas.draw_line(Vector2(x * 0.6, -4), Vector2(x, 20), IRON, 2.0)
	_shape(canvas, [-13, -12, 13, -12, 8, -2, -8, -2], IRON)
	_oval(canvas, Vector2(0, -12), Vector2(13, 4), EMBER)
	var lick := 3.0 * breath
	_shape(canvas, [-8, -12, -3, -24 - lick, 0, -14, 4, -28 - lick, 8, -12], FLAME)
	_shape(canvas, [-3, -12, 1, -20 - lick, 4, -12], FLAME.lightened(0.25))


## A standing stone with a Norse knot of runes, faintly lit.
static func _runestone(canvas: CanvasItem, tint: Dictionary, time: float) -> void:
	var glow := Color(EMBER.lightened(0.1), 0.45 + 0.2 * sin(time * 0.7))
	_oval(canvas, Vector2(6, 22), Vector2(20, 7), SHADOW)
	_shape(canvas, [-12, 22, -14, -10, -6, -30, 6, -32, 14, -14, 12, 22], ROCK)
	canvas.draw_line(Vector2(-13, -8), Vector2(-12, 20), ROCK.lightened(0.15), 2.0)
	_line(canvas, [0, -22, 0, 12], glow, 2.0)
	_line(canvas, [0, -16, 6, -10, 0, -4], glow, 2.0)
	_line(canvas, [0, 0, -6, 6], glow, 2.0)
	_shape(canvas, [8, 22, 14, 14, 20, 20, 16, 24], tint["shade"])
