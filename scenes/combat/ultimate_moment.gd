class_name UltimateMoment
extends Control
## The short big moment of an ultimate (#750): the caster's aura in its element's colour, a large
## element effect that reaches the targets, a heavy impact on each and the name on a dark ribbon. A
## `full` cast also darkens the ground, draws the caster in close-up and slows the fight. `ground`
## goes under the units, this node over them; the effects pass in front of the ribbons. Durations are real seconds at x1, divided by the
## replay speed. Display only: the log is untouched.

const LENGTH := 0.9
## When the effect reaches its targets: the hits of the ultimate show then.
const LANDS := 0.5
## Before this the power gathers; then the effect flies.
const GATHER := 0.22
## The replay clock during a full cast.
const SLOW := 0.35
## Simulated seconds between two full casts.
const COOLDOWN := 3.0
const DIM_ALPHA := 0.45
## Whole pixel scales of the close-up, over the 2x of a unit and the 3x of a boss.
const CLOSE_UP := 3
const BOSS_CLOSE_UP := 4
const AURA_RADIUS := 44.0
const IMPACT_RADIUS := 58.0
const RIBBON_HEIGHT := 52.0
const PORTRAIT := 44
## Height of each side's ribbon, as a share of the screen: never over its own caster.
const RIBBON_AT := {"player": 0.46, "enemy": 0.36}
const SEED := 750

## Under the units: the darkened ground and the auras.
var ground := Control.new()

## Over the ribbons: the close-up, the flight and the impacts.
var _front := Control.new()
var _casts: Array[Dictionary] = []  # {caster, targets, element, side, age, speed, full, still, seeds}
var _ribbons := {}  # side -> {panel, portrait, name}
var _last_full := -INF
var _rng := Rng.new(SEED)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	ground.draw.connect(_draw_ground)
	for side: String in RIBBON_AT:
		_ribbons[side] = _build_ribbon(side)
	_front.mouse_filter = MOUSE_FILTER_IGNORE
	_front.set_anchors_preset(PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	add_child(_front)
	set_process(false)


## Whether a full cast may start at `fight_time`; taken if it may.
func claim_full(fight_time: float) -> bool:
	if fight_time - _last_full < COOLDOWN:
		return false
	_last_full = fight_time
	return true


## `cast`: {caster (global point of its picture's centre), targets (global points), element, side,
## speed, full, still (reduced motion), name, texture (may be null), boss}.
func play(cast: Dictionary) -> void:
	var entry := cast.duplicate()
	entry["caster"] = cast["caster"] - global_position
	var targets: Array[Vector2] = []
	for point: Vector2 in cast["targets"]:
		targets.append(point - global_position)
	entry["targets"] = targets
	entry["age"] = 0.0
	var seeds: Array[Vector2] = []
	for i in 14:
		seeds.append(Vector2(_rng.next_float(), _rng.next_float()))
	entry["seeds"] = seeds
	_casts.append(entry)
	var ribbon: Dictionary = _ribbons[entry["side"]]
	ribbon["name"].text = entry["name"]
	ribbon["portrait"].texture = entry["texture"]
	ribbon["portrait"].visible = entry["texture"] != null
	ribbon["panel"].show()
	_place_ribbons()
	set_process(true)
	_redraw()


## How fast the replay clock runs now.
func time_scale() -> float:
	return SLOW if _casts.any(func(cast: Dictionary) -> bool: return cast["full"]) else 1.0


func is_playing() -> bool:
	return not _casts.is_empty()


func get_casts() -> Array[Dictionary]:
	return _casts


## The name on the ribbon of `side`, "" when hidden.
func get_ribbon_text(side: String) -> String:
	return _ribbons[side]["name"].text if _ribbons[side]["panel"].visible else ""


func get_ribbon(side: String) -> Control:
	return _ribbons[side]["panel"]


## Ends every cast at once (skip to result, new fight).
func clear() -> void:
	_casts.clear()
	_last_full = -INF
	_end_ribbons()
	set_process(false)
	_redraw()


func step(delta: float) -> void:
	for cast in _casts:
		cast["age"] += delta * cast["speed"]
	_casts = _casts.filter(func(cast: Dictionary) -> bool: return cast["age"] < LENGTH)
	_end_ribbons()
	if _casts.is_empty():
		set_process(false)
	else:
		_place_ribbons()
	_redraw()


func _process(delta: float) -> void:
	step(delta)


func _redraw() -> void:
	_front.queue_redraw()
	ground.queue_redraw()


func _end_ribbons() -> void:
	for side: String in _ribbons:
		if not _casts.any(func(cast: Dictionary) -> bool: return cast["side"] == side):
			_ribbons[side]["panel"].hide()


func _place_ribbons() -> void:
	for side: String in _ribbons:
		var panel: Control = _ribbons[side]["panel"]
		panel.position = Vector2(0, roundf(size.y * RIBBON_AT[side]))
		panel.size = Vector2(size.x, RIBBON_HEIGHT)


func _build_ribbon(side: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiPalette.OUTLINE, 0.9)
	style.border_color = UiPalette.FRAME
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.content_margin_left = 8
	style.content_margin_right = 8
	panel.add_theme_stylebox_override(&"panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", 22)
	title.add_theme_color_override(&"font_color", UiPalette.GLOW)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.custom_minimum_size.x = 240.0
	title.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(title)
	panel.name = "Ribbon_" + side
	panel.hide()
	add_child(panel)
	return {"panel": panel, "portrait": portrait, "name": title}


static func _color(element: String) -> Color:
	return FightEffects.STYLES.get(element, FightEffects.PLAIN)["color"]


## Rises fast, holds, then leaves.
static func _presence(age: float) -> float:
	return clampf(minf(age / 0.12, (LENGTH - age) / 0.2), 0.0, 1.0)


func _draw_ground() -> void:
	for cast in _casts:
		var alpha := _presence(cast["age"])
		if cast["full"]:
			ground.draw_rect(Rect2(Vector2.ZERO, ground.size), Color(0, 0, 0, DIM_ALPHA * alpha))
	for cast in _casts:
		var alpha := _presence(cast["age"])
		var color := _color(cast["element"])
		# Under the feet, flat on the ground.
		var pulse: float = 1.0 if cast["still"] else 1.0 + 0.12 * sin(cast["age"] * 24.0)
		ground.draw_set_transform(cast["caster"] + Vector2(0, 28), 0.0, Vector2(1.0, 0.4) * pulse)
		ground.draw_circle(Vector2.ZERO, AURA_RADIUS, Color(color, 0.35 * alpha))
		ground.draw_arc(Vector2.ZERO, AURA_RADIUS, 0.0, TAU, 40, Color(color, 0.9 * alpha), 4.0)
		ground.draw_set_transform(Vector2.ZERO)


func _draw_front() -> void:
	for cast in _casts:
		if cast["full"] and cast["texture"] != null:
			_draw_close_up(cast)
		var age: float = cast["age"]
		var color := _color(cast["element"])
		for target: Vector2 in cast["targets"]:
			if cast["still"]:
				_front.draw_arc(target, IMPACT_RADIUS * 0.6, 0.0, TAU, 40,
						Color(color, _presence(age)), 4.0)
			elif age >= LANDS:
				_draw_impact(cast, target, color, (age - LANDS) / (LENGTH - LANDS))
			elif age >= GATHER:
				_draw_flight(cast, target, color, (age - GATHER) / (LANDS - GATHER))


func _draw_close_up(cast: Dictionary) -> void:
	var texture: Texture2D = cast["texture"]
	var scale_px := BOSS_CLOSE_UP if cast["boss"] else CLOSE_UP
	var drawn := texture.get_size() * scale_px
	# Held while the power gathers and flies.
	if cast["age"] > LANDS:
		return
	var at: Vector2 = (cast["caster"] - Vector2(drawn.x / 2.0, drawn.y * 0.6)).round()
	at.x = clampf(at.x, 0.0, maxf(size.x - drawn.x, 0.0))
	_front.draw_texture_rect(texture, Rect2(at, drawn), false)


## The element on its way: thrown from the caster or falling from above.
func _draw_flight(cast: Dictionary, target: Vector2, color: Color, share: float) -> void:
	var from: Vector2 = cast["caster"]
	var at := from.lerp(target, share)
	var fall := Vector2(target.x, lerpf(target.y - 220.0, target.y, share * share))
	var heading := (target - from).normalized()
	var across := heading.orthogonal()
	var seeds: Array = cast["seeds"]
	match cast["element"]:
		"flame", "mist":
			for i in 6:
				var back: Vector2 = at - heading * (i * 13.0) + across * (seeds[i].x - 0.5) * 16.0
				_front.draw_circle(back, 22.0 - i * 3.0, Color(color, 0.85 - i * 0.12))
			_front.draw_circle(at, 10.0, Color(color.lightened(0.5), 0.9))
		"tide":
			for i in 3:
				var back := at - heading * (i * 16.0)
				_front.draw_arc(back, 34.0 - i * 6.0, heading.angle() - 1.2, heading.angle() + 1.2, 20,
						Color(color.lightened(0.3 - i * 0.15), 0.95 - i * 0.25), 9.0 - i * 2.0)
		"sylve":
			for i in 12:
				var lag: float = clampf(share * 1.35 - seeds[i].y * 0.35, 0.0, 1.0)
				var leaf: Vector2 = from.lerp(target, lag) + across * sin(lag * TAU + i) * 30.0
				var long: Vector2 = Vector2.from_angle(i + lag * 9.0) * 10.0
				_front.draw_colored_polygon(PackedVector2Array([leaf + long, leaf + long.orthogonal() * 0.45,
						leaf - long, leaf - long.orthogonal() * 0.45]), color)
		"rock":
			for i in 3:
				var rock := fall + Vector2((i - 1) * 26.0, -absf(i - 1) * 36.0)
				var side := 30.0 - absf(i - 1) * 8.0
				_front.draw_rect(Rect2(rock - Vector2.ONE * side / 2.0, Vector2.ONE * side), color)
				_front.draw_rect(Rect2(rock - Vector2.ONE * side / 2.0, Vector2.ONE * side),
						color.darkened(0.55), false, 3.0)
		"storm":
			var top := Vector2(target.x, maxf(target.y - 260.0, 0.0))
			var bolt := PackedVector2Array([top])
			for i in range(1, 6):
				bolt.append(top.lerp(target, i / 6.0 * share) + Vector2((seeds[i].x - 0.5) * 44.0, 0))
			bolt.append(top.lerp(target, share))
			_front.draw_polyline(bolt, color, 8.0)
			_front.draw_polyline(bolt, color.lightened(0.7), 3.0)
		"frost":
			for i in 5:
				var tip := fall + Vector2((i - 2) * 18.0, -seeds[i].y * 50.0)
				_front.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -30),
						tip + Vector2(0, -40), tip + Vector2(7, -30)]), color)
		_:
			var width := 44.0 * share
			_front.draw_rect(Rect2(target.x - width / 2.0, 0.0, width, target.y), Color(color, 0.55))
			_front.draw_rect(Rect2(target.x - width / 6.0, 0.0, width / 3.0, target.y),
					Color(color.lightened(0.6), 0.8))


func _draw_impact(cast: Dictionary, target: Vector2, color: Color, share: float) -> void:
	var fade := 1.0 - share
	var reach := IMPACT_RADIUS * (0.35 + share * 0.65)
	_front.draw_circle(target, reach * 0.7, Color(color, 0.45 * fade))
	_front.draw_arc(target, reach, 0.0, TAU, 40, Color(color, fade), 3.0 + 6.0 * fade)
	for seed_point: Vector2 in cast["seeds"]:
		var out := Vector2.from_angle(seed_point.x * TAU)
		var at := target + out * reach * (0.6 + seed_point.y * 0.8)
		var side := 9.0 * fade + 2.0
		_front.draw_rect(Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side),
				Color(color.lightened(0.25), fade))
