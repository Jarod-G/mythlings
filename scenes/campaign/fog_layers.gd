class_name FogLayers
extends Control
## The Mist (#807): `fog.png` drifting slowly in two layers and a few faint lights. Still with
## reduced motion. Display only.

const FOG := preload("res://assets/sprites/ambiance/fog.png")
const SCALE := 2.0
## Pixels a second, per layer.
const SPEEDS: Array[float] = [6.0, -11.0]
const ALPHAS: Array[float] = [1.0, 0.45]
## Where the lights sit, as a share of the size, and their colours.
const LIGHTS: Array = [[Vector2(0.22, 0.26), Color("63c7d8")], [Vector2(0.82, 0.58), Color("e8a33d")],
		[Vector2(0.36, 0.8), Color("b88ae0")]]
const LIGHT_RADIUS := 48.0

var _time := 0.0
var _glow: GradientTexture2D


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = gradient
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)


func _process(delta: float) -> void:
	if is_visible_in_tree() and not Motion.is_reduced():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var tile := FOG.get_size() * SCALE
	for layer in SPEEDS.size():
		# Every other copy is mirrored: the picture's sides do not match each other.
		var shift := fposmod(_time * SPEEDS[layer] + layer * tile.x / 2.0, tile.x * 2.0)
		# The second layer is shifted down so its clouds do not sit on the first's.
		for y in [-layer * 200.0, tile.y - layer * 200.0]:
			for i in range(-2, 2):
				var across := -tile.x if i % 2 != 0 else tile.x
				draw_texture_rect(FOG, Rect2(floorf(shift) + i * tile.x, y, across, tile.y), false,
						Color(1, 1, 1, ALPHAS[layer]))
	for i in LIGHTS.size():
		var pulse := 1.0 + 0.15 * sin(_time * 1.3 + i * 2.0)
		var radius := LIGHT_RADIUS * pulse
		draw_texture_rect(_glow, Rect2(size * LIGHTS[i][0] - Vector2.ONE * radius,
				Vector2.ONE * radius * 2.0), false, LIGHTS[i][1])
