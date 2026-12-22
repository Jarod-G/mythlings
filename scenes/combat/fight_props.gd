class_name FightProps
extends RefCounted
## The objects that tell the mode grounds apart (E10-20): where each one stands and how it is
## drawn, seen at 3/4 from above. They keep to the sides and the middle band, between the unit
## columns. Muted like the ground. Display only.

## Place -> [id, x, y, scale]; x and y are shares of the screen, a negative scale mirrors.
const LAYOUT := {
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
const CENTRE_PROPS: Array[String] = ["well_rim", "runic_circle", "glyph"]

const IRON := Color("565366")
const WAX := Color("7d7360")
const FLAME := Color("80603a")
const BASALT := Color("4a3a3c")
const EMBER := Color("80482e")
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
			"ash_crack":
				_ash_crack(canvas, tint, time + at.y * 0.02)
			"pillar":
				_pillar(canvas, tint)
			"fallen_pillar":
				_fallen_pillar(canvas, tint)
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
