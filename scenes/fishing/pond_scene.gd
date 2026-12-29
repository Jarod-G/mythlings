class_name PondScene
extends Control
## The moonlit pond of La Pêche (#717, #967): fish shadows, the Conteur and his companion on the
## pier, the line cast in an arc, the float that dips then goes under with "!", the fight with the rod
## bent the more the fish is big (#994), then the fish leaping out with rays, stars and hearts, or the
## line snapping and the Conteur looking sad. The screen drives the phases. With reduced motion
## only what the player must read moves: no drift, drop, ray, hop or shake. Display only.

enum Phase { IDLE, CAST, NIBBLE, BITE, PULL, LEAP, SHOW, SNAPPED }

const POND := preload("res://assets/sprites/ambiance/pond.png")
## The Conteur with his rod, one picture a moment (29/12).
const ANGLER := {
	"stand": preload("res://assets/sprites/fishing/angler_stand.png"),
	"cast": preload("res://assets/sprites/fishing/angler_cast.png"),
	"pull": preload("res://assets/sprites/fishing/angler_pull.png"),
	"joy": preload("res://assets/sprites/fishing/angler_joy.png"),
}
## The end of the rod in each picture, in its own pixels.
const TIPS := {"stand": Vector2(65, 26), "cast": Vector2(49, 27), "pull": Vector2(57, 30),
		"joy": Vector2(43, 18)}
## Top left of an angler picture: its feet on the pier.
const ANGLER_AT := Vector2(36, 238)
const FLOAT := preload("res://assets/sprites/fishing/float.png")
const SPLASH := preload("res://assets/sprites/fishing/splash.png")
## Part of the cast he spends swinging the rod.
const SWING := 0.6
const CONTEUR_SAD := preload("res://assets/sprites/storyteller/pose_sad.png")
## Moves the whole picture up so the pier and the float clear the bottom panel.
const LIFT := 64.0
## The height of this control on a 360x640 screen: a taller one moves the picture down by half the
## spare height.
const BASE_HEIGHT := 556.0
## Where the words start in the picture: just under the pier.
const WORDS_TOP := 424.0
## Points of the 360x640 picture at 2x.
const CONTEUR_AT := Vector2(52, 286)
const CONTEUR_SIDE := 96.0
const COMPANION_AT := Vector2(8, 312)
const COMPANION_SIDE := 72.0
## Where the float may land, and where the shadows swim.
const WATER := Rect2(190, 404, 124, 86)
const SWIM := Rect2(160, 414, 180, 90)
const SHADOWS := 5
const FISH_PIXEL := 3.0
## The caught fish.
const SHOWN_AT := Vector2(236, 306)
const SHOWN_PIXEL := 5.0
const RAYS := 10
const RAY_REACH := 150.0
const CAST_SECONDS := 0.45
const LEAP_SECONDS := 0.7
## The float dips once in this time while the fish nibbles.
const DIP_SECONDS := 0.6
const RING_SECONDS := 1.0
const FIREFLIES: Array[Vector2] = [Vector2(40, 190), Vector2(96, 236), Vector2(304, 208),
		Vector2(330, 332), Vector2(212, 262), Vector2(24, 366)]
## The mist bands: height, pixels a second.
const MIST: Array[Vector2] = [Vector2(232, 7.0), Vector2(380, -5.0)]
const HEART: Array[String] = [".rr.rr.", "rwrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."]
const STAR: Array[String] = ["..y..", "..y..", "yywyy", ".yyy.", ".y.y."]

var _time := 0.0
var _phase := Phase.IDLE
var _phase_time := 0.0
var _mist: GradientTexture2D
var _random := Rng.new(967)  # Looks only.
var _shadows := []  # {at, way, speed}
var _chosen := 0
var _float := WATER.get_center()
var _companion: Texture2D
var _caught: Texture2D
var _colour := Color.WHITE
var _strength := 0.0  # how big the fish on the line pulls, 0 to 1
var _shake := 0.0
var _rings := []  # {at, age}
var _bits := []  # {at, speed, age, life, kind}
var _heart: ImageTexture
var _star: ImageTexture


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
	_heart = _pixels(HEART, {"r": Color("ff6f8f"), "w": Color.WHITE})
	_star = _pixels(STAR, {"y": Color("ffd84d"), "w": Color.WHITE})
	for i in SHADOWS:
		_shadows.append({"at": Vector2(SWIM.position.x + SWIM.size.x * (i * 2 + 1) / (SHADOWS * 2.0),
				SWIM.position.y + SWIM.size.y * ((i * 3) % SHADOWS) / float(SHADOWS - 1)),
				"way": 1.0 if i % 2 else -1.0, "speed": _between(14.0, 34.0)})


## The picture's corner in this control: centred on wider screens, lower on taller ones.
func get_origin() -> Vector2:
	return Vector2(roundf((size.x - POND.get_width() * 2.0) / 2.0), -LIFT + roundf(maxf(size.y - BASE_HEIGHT, 0.0) / 2.0))


func set_companion(texture: Texture2D) -> void:
	_companion = texture


func get_phase() -> Phase:
	return _phase


func get_float() -> Vector2:
	return _float


## Where each shadow swims, in picture points.
func get_shadows() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for shadow: Dictionary in _shadows:
		points.append(shadow["at"])
	return points


func is_splashing() -> bool:
	return not _bits.is_empty() or not _rings.is_empty()


## Casts at the shadow nearest to `point` (picture points).
func cast_at(point: Vector2) -> void:
	for i in _shadows.size():
		if _shadows[i]["at"].distance_squared_to(point) \
				< _shadows[_chosen]["at"].distance_squared_to(point):
			_chosen = i
	var shadow: Dictionary = _shadows[_chosen]
	_float = (shadow["at"] + Vector2(shadow["way"] * 28.0, -8.0)).clamp(WATER.position, WATER.end)
	_enter(Phase.CAST)


func nibble() -> void:
	_enter(Phase.NIBBLE)


func bite() -> void:
	_enter(Phase.BITE)
	_drops(_float, 12)


## A fish on the line; `strength` from 0 (a small one) to 1.
func hook(strength: float) -> void:
	_strength = clampf(strength, 0.0, 1.0)
	_enter(Phase.PULL)
	_drops(_float, 8)


## One tap of the fight.
func tug() -> void:
	if not Motion.is_reduced():
		_shake = 1.0 + 3.0 * _strength
	_drops(_float, 3)


## The line breaks, the fish is gone.
func snap() -> void:
	_enter(Phase.SNAPPED)
	_drops(_float, 16)
	_shadows[_chosen]["speed"] = 110.0


func is_sad() -> bool:
	return _phase == Phase.SNAPPED


func leap(picture: Texture2D, colour: Color) -> void:
	_caught = picture
	_colour = colour
	_enter(Phase.LEAP)
	_drops(_float, 30)


func show_catch(picture: Texture2D, colour: Color) -> void:
	_caught = picture
	_colour = colour
	_enter(Phase.SHOW)
	_burst(_star, SHOWN_AT, 24)
	_burst(_heart, SHOWN_AT, 10)


## Back to the quiet pond; `fled` leaves a ripple where the fish was.
func rest(fled := false) -> void:
	if fled:
		_ring(_float)
		_shadows[_chosen]["speed"] = 110.0
	_enter(Phase.IDLE)


func _enter(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_phase_time += delta
	if not Motion.is_reduced():
		_time += delta
		_swim(delta)
		_fall(delta)
	queue_redraw()


func _swim(delta: float) -> void:
	for i in _shadows.size():
		var shadow: Dictionary = _shadows[i]
		if i == _chosen and _phase in [Phase.NIBBLE, Phase.BITE, Phase.PULL]:
			# The fish comes under the float.
			var under := _float + Vector2(-shadow["way"] * 16.0, 14.0)
			shadow["at"] = shadow["at"].lerp(under, minf(delta * 3.0, 1.0))
			continue
		shadow["at"].x += shadow["way"] * shadow["speed"] * delta
		shadow["speed"] = move_toward(shadow["speed"], 24.0, 60.0 * delta)
		if shadow["at"].x > SWIM.end.x:
			shadow["way"] = -1.0
		elif shadow["at"].x < SWIM.position.x:
			shadow["way"] = 1.0


func _fall(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, 20.0 * delta)
	for ring: Dictionary in _rings:
		ring["age"] += delta
	_rings = _rings.filter(func(ring: Dictionary) -> bool: return ring["age"] < RING_SECONDS)
	for bit: Dictionary in _bits:
		bit["age"] += delta
		bit["at"] += bit["speed"] * delta
		bit["speed"].y += 200.0 * delta
	_bits = _bits.filter(func(bit: Dictionary) -> bool: return bit["age"] < bit["life"])


func _between(low: float, high: float) -> float:
	return low + _random.next_float() * (high - low)


func _ring(at: Vector2) -> void:
	if not Motion.is_reduced():
		_rings.append({"at": at, "age": 0.0})


func _drops(at: Vector2, count: int) -> void:
	if Motion.is_reduced():
		return
	_ring(at)
	for i in count:
		_bits.append({"at": at, "speed": Vector2(_between(-50, 50), _between(-110, -30)),
				"age": 0.0, "life": _between(0.4, 0.9), "kind": null})


func _burst(picture: Texture2D, at: Vector2, count: int) -> void:
	if Motion.is_reduced():
		return
	for i in count:
		_bits.append({"at": at, "speed": Vector2(_between(-130, 130), _between(-170, 20)),
				"age": 0.0, "life": _between(0.8, 1.7), "kind": picture})


func _draw() -> void:
	var origin := get_origin()
	if _shake > 0.0:
		origin += Vector2(sin(_time * 71.0), cos(_time * 53.0)) * _shake
	AmbiancePicture.cover(self, POND, origin, size)
	draw_set_transform(origin)
	for band in MIST:
		var x := fposmod(_time * band.y, 560.0) - 200.0
		draw_texture_rect(_mist, Rect2(x, band.x, 240, 56), false)
	_draw_shadows(origin)
	for ring: Dictionary in _rings:
		var age: float = ring["age"] / RING_SECONDS
		draw_set_transform(origin + ring["at"], 0.0, Vector2(1.0, 0.34))
		draw_arc(Vector2.ZERO, 6.0 + 30.0 * age, 0.0, TAU, 24, Color(UiPalette.TEXT, 1.0 - age), 2.0)
	draw_set_transform(origin)
	var still := Motion.is_reduced()
	if _phase == Phase.SHOW and not still:
		_draw_rays(origin)
	var hop := 0.0 if still or _phase != Phase.SHOW else absf(sin(_time * 8.0)) * 14.0
	if _companion:
		var lift := hop if still or _phase != Phase.BITE else absf(sin(_time * 10.0)) * 12.0
		draw_texture_rect(_companion, Rect2(COMPANION_AT - Vector2(0, lift),
				Vector2.ONE * COMPANION_SIDE), false)
	if is_sad():
		draw_texture_rect(CONTEUR_SAD, Rect2(CONTEUR_AT, Vector2.ONE * CONTEUR_SIDE), false)
	else:
		var angler: Texture2D = ANGLER[get_pose()]
		draw_texture_rect(angler, Rect2(ANGLER_AT + _tug() - Vector2(0, hop),
				angler.get_size() * 2.0), false)
	_draw_line(hop)
	if _phase == Phase.BITE:
		_draw_alert()
	elif _phase == Phase.LEAP:
		var t := 1.0 if still else minf(_phase_time / LEAP_SECONDS, 1.0)
		var at := _float.lerp(SHOWN_AT, t) - Vector2(0, sin(t * PI) * 110.0)
		_draw_fish(origin, _caught, at, lerpf(FISH_PIXEL, SHOWN_PIXEL, t), 0.0 if still else t * TAU * 2.0)
	elif _phase == Phase.SHOW:
		var swing := 0.0 if still else sin(_time * 6.0) * 0.09
		var bounce := 0.0 if still else sin(_time * 4.0) * 5.0
		_draw_fish(origin, _caught, SHOWN_AT + Vector2(0, bounce), SHOWN_PIXEL, swing)
	for bit: Dictionary in _bits:
		var picture: Texture2D = bit["kind"]
		if picture:
			draw_texture_rect(picture, Rect2(bit["at"], picture.get_size() * 2.0), false)
		else:
			draw_rect(Rect2(bit["at"], Vector2(3, 3)), Color(UiPalette.TEXT, 0.9))
	for i in FIREFLIES.size():
		var at := FIREFLIES[i] + Vector2(sin(_time * 0.7 + i), cos(_time * 0.9 + i * 2.0)) * 10.0
		var glow := 0.55 + 0.45 * sin(_time * 1.8 + i * 1.7)
		draw_circle(at, 4.0, Color(UiPalette.GLOW, 0.18 * glow))
		draw_rect(Rect2(at - Vector2.ONE, Vector2.ONE * 2.0), Color(UiPalette.GLOW, glow))


## A picture of a fish centred on `at`, then the transform is the picture's again.
func _draw_fish(origin: Vector2, picture: Texture2D, at: Vector2, pixel: float, turn := 0.0,
		tint := Color.WHITE, mirrored := false) -> void:
	draw_set_transform(origin + at, turn, Vector2(-1.0 if mirrored else 1.0, 1.0))
	var side := FishArt.SIZE * pixel
	draw_texture_rect(picture, Rect2(-side / 2.0, side), false, tint)
	draw_set_transform(origin)


func _draw_shadows(origin: Vector2) -> void:
	for i in _shadows.size():
		if i == _chosen and _phase in [Phase.LEAP, Phase.SHOW]:
			continue
		var shadow: Dictionary = _shadows[i]
		var at: Vector2 = shadow["at"]
		if i == _chosen and _phase == Phase.PULL and not Motion.is_reduced():
			at.x += sin(_time * 22.0) * 4.0
		_draw_fish(origin, FishArt.texture(), at, FISH_PIXEL + i % 2, 0.0, Color(1, 1, 1, 0.85),
				shadow["way"] > 0.0)


func _draw_line(hop: float) -> void:
	var still := Motion.is_reduced()
	if is_sad():
		return
	var tip: Vector2 = ANGLER_AT + _tug() + TIPS[get_pose()] * 2.0 - Vector2(0, hop)
	if not _phase in [Phase.CAST, Phase.NIBBLE, Phase.BITE, Phase.PULL]:
		return
	var bob := _float
	match _phase:
		Phase.CAST:
			var t := 1.0 if still else minf(_phase_time / CAST_SECONDS, 1.0)
			bob = tip.lerp(_float, t) - Vector2(0, sin(t * PI) * 90.0)
		Phase.NIBBLE:
			# A short dip at the end of each beat.
			bob.y += 5.0 if fmod(_phase_time, DIP_SECONDS) > DIP_SECONDS * 0.7 else 0.0
		Phase.BITE:
			bob.y += 10.0
		Phase.PULL:
			bob += Vector2(0.0 if still else sin(_time * 22.0) * 7.0, 6.0)
	var line := PackedVector2Array()
	var sag := tip.lerp(bob, 0.5) + Vector2(0, 0.0 if _phase == Phase.PULL else 22.0)
	for i in 11:
		var t := i / 10.0
		line.append(tip.lerp(sag, t).lerp(sag.lerp(bob, t), t))
	draw_polyline(line, Color(UiPalette.TEXT, 0.8), 1.0)
	var side := FLOAT.get_size()
	if _phase == Phase.BITE:
		# Under water only the top of the float shows.
		draw_texture_rect_region(FLOAT, Rect2(bob - Vector2(side.x / 2.0, side.y / 2.0),
				Vector2(side.x, side.y / 2.0)), Rect2(0, 0, side.x, side.y / 2.0))
	else:
		draw_texture_rect(FLOAT, Rect2(bob - side / 2.0, side), false)
	if _phase in [Phase.BITE, Phase.PULL]:
		var spray := SPLASH.get_size() * (1.0 if still else 1.0 + 0.15 * sin(_time * 18.0))
		draw_texture_rect(SPLASH, Rect2(bob - Vector2(spray.x / 2.0, spray.y * 0.7), spray), false)


## The picture of the Conteur now.
func get_pose() -> String:
	match _phase:
		Phase.CAST:
			return "cast" if _phase_time < CAST_SECONDS * SWING and not Motion.is_reduced() else "stand"
		Phase.PULL:
			return "pull"
		Phase.LEAP, Phase.SHOW:
			return "joy"
	return "stand"


## A big fish drags him a little.
func _tug() -> Vector2:
	if _phase != Phase.PULL or Motion.is_reduced():
		return Vector2.ZERO
	return Vector2(sin(_time * 22.0) * (0.5 + 2.0 * _strength), 0.0)


func _draw_alert() -> void:
	var at := CONTEUR_AT + Vector2(52, -26)
	draw_rect(Rect2(at + Vector2(-13, -2), Vector2(26, 34)), UiPalette.OUTLINE)
	draw_rect(Rect2(at + Vector2(-11, 0), Vector2(22, 30)), Color.WHITE)
	draw_rect(Rect2(at + Vector2(-3, 4), Vector2(6, 15)), UiPalette.DANGER)
	draw_rect(Rect2(at + Vector2(-3, 22), Vector2(6, 5)), UiPalette.DANGER)


func _draw_rays(origin: Vector2) -> void:
	draw_set_transform(origin + SHOWN_AT, _time * 0.5)
	var ray := PackedVector2Array([Vector2.ZERO, Vector2(-22, -RAY_REACH), Vector2(22, -RAY_REACH)])
	for i in RAYS:
		draw_set_transform(origin + SHOWN_AT, _time * 0.5 + TAU * i / RAYS)
		draw_colored_polygon(ray, Color(_colour, 0.24))
	draw_set_transform(origin)


static func _pixels(rows: Array[String], colours: Dictionary) -> ImageTexture:
	var image := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			if colours.has(rows[y][x]):
				image.set_pixel(x, y, colours[rows[y][x]])
	return ImageTexture.create_from_image(image)
