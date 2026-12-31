class_name FightEffects
extends Control
## The effects drawn over the replay (E10-20b): an attack trail and an impact per element, the glow
## an ultimate gathers while the floor around its caster darkens, and a light shake on big hits and
## KOs. Small, never a flash; nothing at all with "reduce motion" on. One node draws everything.
## Durations are real seconds at x1, divided by the replay speed. Display only.

enum Kind { TRAIL, IMPACT, CHARGE, KNOCKOUT, HEAL }

## Element -> the shape of its particles, how they move and their color. No saturated red.
const STYLES := {
	"flame": {"shape": "ember", "gravity": -70.0, "color": Color("f77622")},
	"tide": {"shape": "drop", "gravity": 150.0, "color": Color("0099db")},
	"sylve": {"shape": "leaf", "gravity": 35.0, "color": Color("63c74d")},
	"rock": {"shape": "chip", "gravity": 190.0, "color": Color("b86f50")},
	"storm": {"shape": "bolt", "gravity": 0.0, "color": Color("feae34")},
	"frost": {"shape": "shard", "gravity": 55.0, "color": Color("2ce8f5")},
	"light": {"shape": "ray", "gravity": 0.0, "color": Color("fee761")},
	"mist": {"shape": "puff", "gravity": -25.0, "color": Color("b55088")},
}
const PLAIN := {"shape": "chip", "gravity": 80.0, "color": Color("c9b89a")}
const SECONDS := {Kind.TRAIL: 0.18, Kind.IMPACT: 0.4, Kind.CHARGE: 0.6, Kind.KNOCKOUT: 0.5, Kind.HEAL: 0.6}
const PARTICLES := {Kind.TRAIL: 5, Kind.IMPACT: 7, Kind.CHARGE: 10, Kind.KNOCKOUT: 10, Kind.HEAL: 0}
## The pixel art strips played with the particles, once each.
const STRIPS := {Kind.IMPACT: "hit", Kind.KNOCKOUT: "ko", Kind.HEAL: "heal"}
const STRIP_PATH := "res://assets/sprites/fx/fx_%s.png"
const STRIP_FRAME := 44
const STRIP_SCALE := 2
## Oldest effects leave first, so that a crowded fight stays smooth.
const MAX_ALIVE := 24
const SPEED_PIXELS := 62.0
const CHARGE_RADIUS := 38.0
## The darkened ring around a caster: its middle, its width and how dark it gets.
const DIM_RADIUS := 62.0
const DIM_WIDTH := 44.0
const DIM_ALPHA := 0.3
const SHAKE_SECONDS := 0.2
const SHAKE_PIXELS := 3.0
const SEED := 299

## Moved together by a shake.
var shaken: Array[Control] = []

var _strips := {}  # Kind -> Texture2D, loaded with the replay
var _alive: Array[Dictionary] = []  # {kind, element, from, to, speed, age, seeds}
var _shake_wait := 0.0
var _shake_left := 0.0
var _shake_length := 0.0
var _shake_pixels := SHAKE_PIXELS
var _rng := Rng.new(SEED)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for kind: Kind in STRIPS:
		_strips[kind] = load(STRIP_PATH % STRIPS[kind])
	set_process(false)


## From the attacker to its target (global points).
func trail(from: Vector2, to: Vector2, element: String, speed: float) -> void:
	_add(Kind.TRAIL, element, from, to, speed, 0.0)


## Where a hit lands, after `delay`. `slash`: with the strip of a basic hit.
func impact(at: Vector2, element: String, speed: float, delay: float = 0.0,
		slash := true) -> void:
	_add(Kind.IMPACT, element, at, at, speed, delay)
	if not slash and not _alive.is_empty():
		_alive[-1]["bare"] = true


## The power an ultimate gathers on its caster.
func charge(at: Vector2, element: String, speed: float) -> void:
	_add(Kind.CHARGE, element, at, at, speed, 0.0)


func knockout(at: Vector2, element: String, speed: float, delay: float = 0.0) -> void:
	_add(Kind.KNOCKOUT, element, at, at, speed, delay)


## Life given back to a monster.
func heal(at: Vector2, speed: float, delay: float = 0.0) -> void:
	_add(Kind.HEAL, "", at, at, speed, delay)


## A short sideways shake of `shaken`; one at a time.
func shake(speed: float, delay: float = 0.0, pixels: float = SHAKE_PIXELS) -> void:
	if Motion.is_reduced() or is_shaking():
		return
	_shake_wait = delay / speed
	_shake_length = SHAKE_SECONDS / speed
	_shake_left = _shake_length
	_shake_pixels = pixels
	set_process(true)


func is_shaking() -> bool:
	return _shake_left > 0.0


## The effects alive, oldest first.
func get_effects() -> Array[Dictionary]:
	return _alive


## Whether the floor darkens around a caster now.
func is_dimming() -> bool:
	return _alive.any(func(effect: Dictionary) -> bool:
		return effect["kind"] == Kind.CHARGE and effect["dim"])


## Ends everything at once (skip to result, new fight).
func clear() -> void:
	_alive.clear()
	_shake_wait = 0.0
	_shake_left = 0.0
	_move_shaken(0.0)
	set_process(false)
	queue_redraw()


func step(delta: float) -> void:
	for effect in _alive:
		effect["age"] += delta * effect["speed"]
	_alive = _alive.filter(func(effect: Dictionary) -> bool:
		return effect["age"] < SECONDS[effect["kind"]])
	if _shake_wait > 0.0:
		_shake_wait -= delta
	elif _shake_left > 0.0:
		_shake_left = maxf(_shake_left - delta, 0.0)
		# From side to side, dying down.
		var share := _shake_left / _shake_length
		_move_shaken(_shake_pixels * share * (1.0 if int(share * 5.0) % 2 == 0 else -1.0))
	if _alive.is_empty() and not is_shaking():
		set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	step(delta)


func _add(kind: Kind, element: String, from: Vector2, to: Vector2, speed: float,
		delay: float) -> void:
	if Motion.is_reduced():
		return
	var seeds: Array[Vector2] = []
	for i in PARTICLES[kind]:
		seeds.append(Vector2(_rng.next_float(), _rng.next_float()))
	# A new darkening only once the last one is gone: no pumping.
	var dim := kind == Kind.CHARGE and not is_dimming()
	# A negative age waits for its time.
	_alive.append({"kind": kind, "element": element, "from": from - global_position,
			"to": to - global_position, "speed": speed, "age": -delay, "seeds": seeds,
			"dim": dim})
	while _alive.size() > MAX_ALIVE:
		_alive.pop_front()
	set_process(true)


func _move_shaken(offset: float) -> void:
	for control in shaken:
		control.offset_transform_enabled = true
		control.offset_transform_position = Vector2(offset, 0)


func _draw() -> void:
	for effect in _alive:
		if effect["age"] < 0.0:
			continue
		var style: Dictionary = STYLES.get(effect["element"], PLAIN)
		var share: float = effect["age"] / SECONDS[effect["kind"]]
		match effect["kind"]:
			Kind.TRAIL:
				_draw_trail(effect, style, share)
			Kind.CHARGE:
				_draw_charge(effect, style, share)
			_:
				if not effect.has("bare"):
					_draw_strip(effect, share)
				_draw_burst(effect, style, share)


func _draw_trail(effect: Dictionary, style: Dictionary, share: float) -> void:
	var from: Vector2 = effect["from"]
	var to: Vector2 = effect["to"]
	for i in effect["seeds"].size():
		var at := clampf(share * 1.3 - i * 0.08, 0.0, 1.0)
		var jitter: Vector2 = (effect["seeds"][i] - Vector2(0.5, 0.5)) * 8.0
		_draw_particle(style, from.lerp(to, at) + jitter, to - from,
				Color(style["color"], 0.9 - i * 0.12), 5.5 - i * 0.6)


## Particles drawn in toward the caster, in a darkened ring.
func _draw_charge(effect: Dictionary, style: Dictionary, share: float) -> void:
	var center: Vector2 = effect["from"]
	var swell := sin(PI * share)
	if effect["dim"]:
		draw_arc(center, DIM_RADIUS, 0.0, TAU, 48, Color(0, 0, 0, DIM_ALPHA * swell), DIM_WIDTH)
	draw_arc(center, CHARGE_RADIUS * (1.0 - share * 0.5), 0.0, TAU, 32,
			Color(style["color"], 0.5 * swell), 2.0)
	for seed_point: Vector2 in effect["seeds"]:
		var out := Vector2.from_angle(seed_point.x * TAU)
		var reach := CHARGE_RADIUS * (1.0 - share) * (0.6 + seed_point.y * 0.6)
		_draw_particle(style, center + out * reach, -out, Color(style["color"], swell), 4.5)


func _draw_strip(effect: Dictionary, share: float) -> void:
	var texture: Texture2D = _strips[effect["kind"]]
	var frame := mini(int(share * texture.get_width() / STRIP_FRAME),
			texture.get_width() / STRIP_FRAME - 1)
	var side := STRIP_FRAME * STRIP_SCALE
	draw_texture_rect_region(texture,
			Rect2((effect["from"] - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side),
			Rect2(frame * STRIP_FRAME, 0, STRIP_FRAME, STRIP_FRAME))


## Particles thrown out from a point, falling or rising as their element does.
func _draw_burst(effect: Dictionary, style: Dictionary, share: float) -> void:
	var center: Vector2 = effect["from"]
	var age: float = effect["age"]
	var big: bool = effect["kind"] == Kind.KNOCKOUT
	for seed_point: Vector2 in effect["seeds"]:
		var velocity := Vector2.from_angle(seed_point.x * TAU) \
				* SPEED_PIXELS * (0.4 + seed_point.y * 0.8) * (1.3 if big else 1.0)
		var offset := velocity * age + Vector2(0, style["gravity"] * age * age)
		_draw_particle(style, center + offset, velocity, Color(style["color"], 1.0 - share),
				(6.0 if big else 4.5) * (1.0 - share * 0.4))


func _draw_particle(style: Dictionary, at: Vector2, heading: Vector2, color: Color,
		scale_px: float) -> void:
	var along := heading.normalized() * scale_px
	var across := along.orthogonal()
	match style["shape"]:
		"ember":
			draw_rect(Rect2(at - Vector2.ONE * scale_px / 2.0, Vector2.ONE * scale_px), color)
		"drop":
			draw_circle(at, scale_px * 0.6, color)
			draw_line(at, at - along * 1.5, color, 1.0)
		"leaf":
			draw_colored_polygon(PackedVector2Array([at + along * 1.4, at + across * 0.6,
					at - along * 1.4, at - across * 0.6]), color)
		"bolt":
			draw_polyline(PackedVector2Array([at - along * 1.6, at + across * 0.7,
					at - across * 0.7, at + along * 1.6]), color, 1.5)
		"shard":
			draw_line(at - along, at + along, color, 1.5)
			draw_line(at - across, at + across, color, 1.5)
		"ray":
			draw_line(at, at + along * 2.5, color, 1.5)
		"puff":
			draw_circle(at, scale_px * 1.4, Color(color, color.a * 0.45))
		_:
			draw_colored_polygon(PackedVector2Array([at + along, at + across, at - along * 0.6]),
					color)
