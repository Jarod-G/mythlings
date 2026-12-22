class_name UltimateMoment
extends Control
## The short big moment of an ultimate (#750): the caster's aura in its element's colour, its
## element's pixel art strip flying or falling to the targets, an impact strip on each and the name on
## a dark ribbon. A `full` cast also darkens the ground, draws the caster in close-up and slows the
## fight. `ground` goes under the units, this node over them; the effects pass behind the ribbons.
## Durations are real seconds at x1, divided by the replay speed. Display only: the log is untouched.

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
## Side of one block of the aura: no smooth line beside the pixel art.
const AURA_PIXEL := 4.0
const STRIPS := "res://assets/sprites/fx/fx_%s_%s.png"
const CAST_FRAME := 48
const CAST_FPS := 12.0
const IMPACT_FRAME := 64
const IMPACT_SECONDS := 0.4
## Whole scales of a strip: the units' own, and a boss's.
const FX_SCALE := 2
const BOSS_FX_SCALE := 3
## The frame of an impact shown still with reduced motion.
const STILL_FRAME := 2
## These come from above; these stand on the ground.
const FALLING: PackedStringArray = ["rock", "storm", "frost"]
const GROUNDED: PackedStringArray = ["tide", "rock"]
## How far above its target a falling effect starts.
const FALL_PIXELS := 220.0
const RIBBON_HEIGHT := 52.0
const PORTRAIT := 44
## Height of each side's ribbon, as a share of the screen: never over its own caster.
const RIBBON_AT := {"player": 0.46, "enemy": 0.36}
const SEED := 750

## Under the units: the darkened ground and the auras.
var ground := Control.new()

## element -> {cast, impact}: loaded with the replay, so that the fight loads nothing.
var _strips := {}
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
	for element: String in FightEffects.STYLES:
		_strips[element] = {"cast": load(STRIPS % [element, "cast"]),
				"impact": load(STRIPS % [element, "impact"])}
	set_process(false)


## Whether a full cast may start at `fight_time`; taken if it may.
func claim_full(fight_time: float) -> bool:
	if fight_time - _last_full < COOLDOWN:
		return false
	_last_full = fight_time
	return true


## `cast`: {caster (global point of its picture's centre), targets ({center, feet (global points),
## boss}), element, side, speed, full, still (reduced motion), name, texture (may be null), boss}.
func play(cast: Dictionary) -> void:
	var entry := cast.duplicate()
	entry["caster"] = cast["caster"] - global_position
	var targets: Array[Dictionary] = []
	for target: Dictionary in cast["targets"]:
		targets.append({"center": target["center"] - global_position,
				"feet": target["feet"] - global_position, "boss": target["boss"]})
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
	queue_redraw()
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


## The strip of `kind` of `element`, the mist's for an unknown one.
func strip(element: String, kind: String) -> Texture2D:
	return _strips.get(element, _strips["mist"])[kind]


func _draw_ground() -> void:
	for cast in _casts:
		if cast["full"]:
			ground.draw_rect(Rect2(Vector2.ZERO, ground.size),
					Color(0, 0, 0, DIM_ALPHA * _presence(cast["age"])))
	for cast in _casts:
		_draw_aura(cast)


## A flat ring of blocks under the caster's feet.
func _draw_aura(cast: Dictionary) -> void:
	var alpha := _presence(cast["age"])
	var color := _color(cast["element"])
	var pulse: float = 1.0 if cast["still"] else 1.0 + 0.12 * sin(cast["age"] * 24.0)
	var middle: Vector2 = cast["caster"] + Vector2(0, 28)
	var radius := Vector2(1.0, 0.4) * AURA_RADIUS * pulse
	var cells := (radius / AURA_PIXEL).ceil()
	for y in range(-int(cells.y), int(cells.y)):
		for x in range(-int(cells.x), int(cells.x)):
			var far := ((Vector2(x, y) + Vector2(0.5, 0.5)) * AURA_PIXEL / radius).length()
			if far <= 1.0:
				ground.draw_rect(Rect2(middle + Vector2(x, y) * AURA_PIXEL,
						Vector2.ONE * AURA_PIXEL), Color(color, alpha * (0.9 if far > 0.72 else 0.35)))


func _draw() -> void:
	for cast in _casts:
		if cast["full"] and cast["texture"] != null:
			_draw_close_up(cast)
		var age: float = cast["age"]
		for target: Dictionary in cast["targets"]:
			if cast["still"]:
				_draw_impact(cast, target, STILL_FRAME, _presence(age))
			elif age >= LANDS:
				var frames := strip(cast["element"], "impact").get_width() / IMPACT_FRAME
				var frame := int((age - LANDS) / IMPACT_SECONDS * frames)
				if frame < frames:
					_draw_impact(cast, target, frame, 1.0)
			elif age >= GATHER:
				_draw_flight(cast, target, (age - GATHER) / (LANDS - GATHER))


func _draw_close_up(cast: Dictionary) -> void:
	var texture: Texture2D = cast["texture"]
	var scale_px := BOSS_CLOSE_UP if cast["boss"] else CLOSE_UP
	var drawn := texture.get_size() * scale_px
	# Held while the power gathers and flies.
	if cast["age"] > LANDS:
		return
	var at: Vector2 = (cast["caster"] - Vector2(drawn.x / 2.0, drawn.y * 0.6)).round()
	at.x = clampf(at.x, 0.0, maxf(size.x - drawn.x, 0.0))
	draw_texture_rect(texture, Rect2(at, drawn), false)


## The element on its way: thrown from the caster or falling from above. The strip points up.
func _draw_flight(cast: Dictionary, target: Dictionary, share: float) -> void:
	var to: Vector2 = target["center"]
	var from: Vector2 = cast["caster"]
	if cast["element"] in FALLING:
		from = to - Vector2(0, FALL_PIXELS)
		share *= share
	var texture := strip(cast["element"], "cast")
	var frames := texture.get_width() / CAST_FRAME
	var side := CAST_FRAME * (BOSS_FX_SCALE if cast["boss"] else FX_SCALE)
	var at := (from.lerp(to, share) - Vector2.ONE * side / 2.0).round()
	# A negative height flips the frame: it goes down.
	var height := -side if to.y > from.y else side
	draw_texture_rect_region(texture, Rect2(at, Vector2(side, height)),
			Rect2(int(cast["age"] * CAST_FPS) % frames * CAST_FRAME, 0, CAST_FRAME, CAST_FRAME))


func _draw_impact(cast: Dictionary, target: Dictionary, frame: int, alpha: float) -> void:
	var side := IMPACT_FRAME * (BOSS_FX_SCALE if target["boss"] else FX_SCALE)
	var middle: Vector2 = target["feet"] if cast["element"] in GROUNDED else target["center"]
	draw_texture_rect_region(strip(cast["element"], "impact"),
			Rect2((middle - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side),
			Rect2(frame * IMPACT_FRAME, 0, IMPACT_FRAME, IMPACT_FRAME), Color(1, 1, 1, alpha))
