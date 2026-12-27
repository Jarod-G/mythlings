class_name WinterGround
extends Control
## The Christmas dressing of the Home camp (E10-70), between the picture and the team: a
## frosty sky, snow caps, ribbons and holly on the lanterns, a decorated fir and a snowman that
## waves when tapped. Display only.

const SNOW := Color("e8f0ff")
const SNOW_SHADE := Color("b8c8e8")
const FROST := Color(0.65, 0.8, 1.0, 0.10)
const RED := Color("a22633")
const HOLLY := Color("3e8948")
const BERRY := Color("e43b44")
const GOLD := Color("feae34")
const FIR := Color("265c42")
const FIR_LIGHT := Color("3e8948")
const TRUNK := Color("3a2a2c")
const BAUBLES: Array[Color] = [Color("e43b44"), Color("feae34"), Color("2ce8f5"), Color("f6757a")]
const WAVE_SECONDS := 1.2
const SNOWMAN_TOUCH := Vector2(48, 64)
const SEED := 318
const PATCHES := 140
## The band of the grass, in picture screen pixels.
const GRASS := Vector2(320, 560)
## The beaten earth around the fire, not grass.
const CLEARING := Rect2(64, 360, 232, 116)
const FIR_FOOT := Vector2(312, 318)
const SNOWMAN_FOOT := Vector2(46, 306)

var _time := 0.0
var _wave := 0.0
var _still := false
var _snowman := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_snowman.custom_minimum_size = SNOWMAN_TOUCH
	_snowman.size = SNOWMAN_TOUCH
	_snowman.gui_input.connect(_on_snowman_input)
	add_child(_snowman)
	resized.connect(_place_snowman)


## Reduce motion: no twinkle, no wave.
func set_still(still: bool) -> void:
	_still = still
	_wave = 0.0
	set_process(not still)
	queue_redraw()


func get_snowman() -> Control:
	return _snowman


func is_waving() -> bool:
	return _wave > 0.0


func wave() -> void:
	if not _still:
		_wave = WAVE_SECONDS


func _process(delta: float) -> void:
	_time += delta
	_wave = maxf(_wave - delta, 0.0)
	queue_redraw()


func _on_snowman_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		wave()


## The picture starts here: everything follows it on a taller screen.
func _origin() -> Vector2:
	return HomeBackdrop.offset_for(size.y)


## Where the fir stands, right of the house; the snowman left of it, above the board.
func _fir_foot() -> Vector2:
	return FIR_FOOT + _origin()


func _snowman_foot() -> Vector2:
	return SNOWMAN_FOOT + _origin()


func _place_snowman() -> void:
	_snowman.position = _snowman_foot() - Vector2(SNOWMAN_TOUCH.x / 2.0, SNOWMAN_TOUCH.y - 8.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, size.y * 0.36), FROST)
	_draw_ground_snow()
	for spot in HomeBackdrop.LANTERNS:
		_dress_lantern(spot + _origin() + Vector2(0, 30))
	_draw_fir(_fir_foot())
	_draw_snowman(_snowman_foot())


## Patches of snow on the grass around the camp, never on an object, a tag or the fire.
func _draw_ground_snow() -> void:
	for patch in snow_patches():
		_cap(patch.get_center(), patch.size / 2.0)


func snow_patches() -> Array[Rect2]:
	var taken: Array[Rect2] = [HomeScreen.PLAY_RECT, CLEARING]
	for place: Array in HomeScreen.PLACES.values():
		taken.append_array(place)
	var rng := Rng.new(SEED)
	var patches: Array[Rect2] = []
	for i in PATCHES:
		var x := rng.next_float() * size.x
		var y := rng.float_range(GRASS.x, GRASS.y)
		var radius := rng.float_range(4.0, 10.0)
		var patch := Rect2(x - radius, y - 2.5, radius * 2.0, 5.0)
		if not taken.any(func(rect: Rect2) -> bool: return rect.grow(2.0).intersects(patch)):
			patches.append(Rect2(patch.position + _origin(), patch.size))
	return patches


func _cap(at: Vector2, radii: Vector2) -> void:
	for pass_: Array in [[Vector2(0, 2), SNOW_SHADE], [Vector2.ZERO, SNOW]]:
		draw_set_transform(at + pass_[0], 0.0, Vector2(1.0, radii.y / radii.x))
		draw_circle(Vector2.ZERO, radii.x, pass_[1])
	draw_set_transform(Vector2.ZERO)


## A red ribbon under the lamp, holly on top.
func _dress_lantern(foot: Vector2) -> void:
	var knot := foot + Vector2(0, -19)
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([knot, knot + Vector2(7 * side, -3),
				knot + Vector2(7 * side, 3)]), BERRY)
		draw_line(knot, knot + Vector2(4 * side, 9), RED, 2.0)
	_holly(foot + Vector2(0, -38))


func _holly(at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([at, at + Vector2(5 * side, -4),
				at + Vector2(10 * side, 0), at + Vector2(5 * side, 3)]), HOLLY)
	draw_circle(at + Vector2(-2, 0), 2.0, BERRY)
	draw_circle(at + Vector2(2, 1), 2.0, BERRY)


func _draw_fir(foot: Vector2) -> void:
	_cap(foot + Vector2(0, 2), Vector2(30, 7))
	draw_rect(Rect2(foot + Vector2(-4, -10), Vector2(8, 10)), TRUNK)
	# Three tiers, the widest first: [base height, half width, height].
	for tier: Vector3 in [Vector3(-8, 28, 32), Vector3(-26, 23, 28), Vector3(-42, 17, 26)]:
		var base := foot + Vector2(0, tier.x)
		var tip := base + Vector2(0, -tier.z)
		var left := base + Vector2(-tier.y, 0)
		var right := base + Vector2(tier.y, 0)
		draw_colored_polygon(PackedVector2Array([tip, right, left]), FIR)
		draw_line(tip, left, FIR_LIGHT, 2.0)
		draw_line(left + Vector2(3, -1), left + Vector2(11, 0), SNOW, 3.0)
		draw_line(right + Vector2(-11, 0), right + Vector2(-3, -1), SNOW, 3.0)
	var spots: Array[Vector2] = [Vector2(-14, -14), Vector2(10, -18), Vector2(-4, -32),
			Vector2(13, -34), Vector2(-9, -48), Vector2(5, -54), Vector2(17, -12)]
	for i in spots.size():
		draw_circle(foot + spots[i], 2.5, BAUBLES[i % BAUBLES.size()])
	for i in 8:
		var at := foot + Vector2((i % 3 - 1) * (14.0 - i), -12.0 - i * 6.5)
		var glow := 1.0 if _still else 0.5 + 0.5 * sin(_time * 3.0 + i * 1.9)
		draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color(1.0, 0.95, 0.6, 0.3 + 0.7 * glow))
	var top := foot + Vector2(0, -70)
	var star := PackedVector2Array()
	for i in 10:
		star.append(top + Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * (7.0 if i % 2 == 0 else 3.0))
	draw_colored_polygon(star, GOLD)


func _draw_snowman(foot: Vector2) -> void:
	_cap(foot + Vector2(0, 1), Vector2(18, 5))
	draw_circle(foot + Vector2(0, -11), 12.0, SNOW)
	draw_circle(foot + Vector2(0, -28), 8.5, SNOW)
	draw_arc(foot + Vector2(0, -11), 12.0, 0.2, 1.6, 8, SNOW_SHADE, 2.0)
	for x: float in [-3.0, 3.0]:
		draw_rect(Rect2(foot + Vector2(x - 1, -31), Vector2(2, 2)), TRUNK)
	draw_colored_polygon(PackedVector2Array([foot + Vector2(0, -28), foot + Vector2(8, -26),
			foot + Vector2(0, -25)]), GOLD)
	draw_rect(Rect2(foot + Vector2(-8, -22), Vector2(16, 3)), BERRY)
	draw_rect(Rect2(foot + Vector2(-9, -37), Vector2(18, 3)), TRUNK)
	draw_rect(Rect2(foot + Vector2(-5, -45), Vector2(10, 8)), TRUNK)
	draw_line(foot + Vector2(10, -14), foot + Vector2(20, -9), TRUNK, 2.0)
	var angle := -2.4 + sin(_wave * 18.0) * 0.5 if _wave > 0.0 else 2.4
	draw_line(foot + Vector2(-10, -15), foot + Vector2(-10, -15) + Vector2.from_angle(angle) * 14.0,
			TRUNK, 2.0)
