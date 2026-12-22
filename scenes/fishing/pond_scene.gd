class_name PondScene
extends Control
## The moonlit pond of La Pêche (#717): the picture, the Conteur on the pier, his rod and line to a
## bobbing float, drifting mist and fireflies. The line bends with the gauge while held, a miss
## splashes. Still with reduced motion. Display only.

const POND := preload("res://assets/sprites/ambiance/pond.png")
const CONTEUR := preload("res://assets/sprites/storyteller/base_default_east.png")
## Moves the whole picture up so the pier and the float clear the bottom panel.
const LIFT := 64.0
## Points of the 360x640 picture at 2x.
const CONTEUR_AT := Vector2(52, 286)
const CONTEUR_SIDE := 96.0
const HAND := Vector2(116, 340)
const TIP := Vector2(190, 296)
const FLOAT := Vector2(262, 408)
## How far the tip gives way at the top of the gauge.
const BEND := Vector2(-14, 34)
const SPLASH_SECONDS := 0.6
const FIREFLIES: Array[Vector2] = [Vector2(40, 190), Vector2(96, 236), Vector2(304, 208),
		Vector2(330, 332), Vector2(212, 262), Vector2(24, 366)]
## The mist bands: height, pixels a second.
const MIST: Array[Vector2] = [Vector2(232, 7.0), Vector2(380, -5.0)]

var _time := 0.0
var _tension := 0.0
var _splash := -1.0
var _mist: GradientTexture2D


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(UiPalette.TEXT, 0.14), Color(UiPalette.TEXT, 0.0)])
	_mist = GradientTexture2D.new()
	_mist.gradient = gradient
	_mist.fill = GradientTexture2D.FILL_RADIAL
	_mist.fill_from = Vector2(0.5, 0.5)
	_mist.fill_to = Vector2(1.0, 0.5)


## The gauge position while the line is held, per mille; 0 lets the rod rest.
func set_tension(per_mille: int) -> void:
	_tension = clampf(per_mille / float(Fishing.GAUGE_MAX), 0.0, 1.0)
	queue_redraw()


func get_tension() -> float:
	return _tension


func splash() -> void:
	if not Motion.is_reduced():
		_splash = 0.0


func is_splashing() -> bool:
	return _splash >= 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Motion.is_reduced():
		return
	_time += delta
	if _splash >= 0.0:
		_splash += delta
		if _splash > SPLASH_SECONDS:
			_splash = -1.0
	queue_redraw()


func _draw() -> void:
	# Everything is placed on the picture: centred on wider screens, carried on past its edges.
	var origin := Vector2(roundf((size.x - POND.get_width() * 2.0) / 2.0), -LIFT)
	AmbiancePicture.cover(self, POND, origin, size)
	draw_set_transform(origin)
	for band in MIST:
		var x := fposmod(_time * band.y, 560.0) - 200.0
		draw_texture_rect(_mist, Rect2(x, band.x, 240, 56), false)
	draw_texture_rect(CONTEUR, Rect2(CONTEUR_AT, Vector2.ONE * CONTEUR_SIDE), false)
	var tip := TIP + BEND * _tension
	var bob := FLOAT + Vector2(0, roundf(sin(_time * 2.2) * 3.0))
	# The rod curves towards the tip, the line sags when slack and straightens when held.
	var rod := PackedVector2Array()
	var bend_point := HAND.lerp(TIP, 0.55) + Vector2(0, -10.0 * _tension)
	for i in 11:
		var t := i / 10.0
		rod.append(HAND.lerp(bend_point, t).lerp(bend_point.lerp(tip, t), t))
	draw_polyline(rod, UiPalette.OUTLINE, 5.0)
	draw_polyline(rod, UiPalette.FRAME, 3.0)
	var line := PackedVector2Array()
	var sag := tip.lerp(bob, 0.5) + Vector2(0, 30.0 * (1.0 - _tension))
	for i in 11:
		var t := i / 10.0
		line.append(tip.lerp(sag, t).lerp(sag.lerp(bob, t), t))
	draw_polyline(line, Color(UiPalette.TEXT, 0.8), 1.0)
	draw_rect(Rect2(bob + Vector2(-4, -6), Vector2(8, 6)), UiPalette.DANGER)
	draw_rect(Rect2(bob + Vector2(-4, 0), Vector2(8, 4)), UiPalette.TEXT)
	if _splash >= 0.0:
		_draw_splash(bob)
	for i in FIREFLIES.size():
		var at := FIREFLIES[i] + Vector2(sin(_time * 0.7 + i), cos(_time * 0.9 + i * 2.0)) * 10.0
		var glow := 0.55 + 0.45 * sin(_time * 1.8 + i * 1.7)
		draw_circle(at, 4.0, Color(UiPalette.GLOW, 0.18 * glow))
		draw_rect(Rect2(at - Vector2.ONE, Vector2.ONE * 2.0), Color(UiPalette.GLOW, glow))


## Rings spreading on the water and drops falling back.
func _draw_splash(at: Vector2) -> void:
	var t := _splash / SPLASH_SECONDS
	var fade := 1.0 - t
	draw_arc(at, 6.0 + 26.0 * t, 0.0, TAU, 24, Color(UiPalette.TEXT, fade), 2.0)
	for i in 6:
		var side := -1.0 if i % 2 else 1.0
		var drop := at + Vector2(side * (6.0 + i * 3.0) * t * 2.0,
				-(36.0 - i * 3.0) * sin(PI * t))
		draw_rect(Rect2(drop, Vector2(3, 3)), Color(UiPalette.TEXT, fade))
