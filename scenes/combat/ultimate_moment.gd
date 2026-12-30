class_name UltimateMoment
extends Control
## The short big moment of an ultimate (#750): the caster's aura in its element's colour, its
## element's pixel art strip flying or falling to the targets, an impact strip on each and a small
## label with the name just above the caster (#855). A `full` cast also darkens the ground, draws the caster in close-up and slows the
## fight. `ground` goes under the units, this node over them; the effects pass behind the labels.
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
## The frames stay near the size of a cell (104 px at 2x): the monsters and their bars must show.
const CHARGE_FRAME := 52
const CAST_FRAME := 44
const CAST_FPS := 12.0
const IMPACT_FRAME := 56
## The monster hit is still seen through.
const IMPACT_ALPHA := 0.85
const IMPACT_SECONDS := 0.4
## Whole scales of a strip: the units' own, and a boss's.
const FX_SCALE := 2
const BOSS_FX_SCALE := 3
## The frame of an impact shown still with reduced motion.
const STILL_FRAME := 2
## These come from above; these stand on the ground.
const FALLING: PackedStringArray = ["rock", "frost"]
## This one strikes at once, its foot on the target.
const STRIKING := "storm"
## The share of the flight after which it shows.
const STRIKE_FROM := 0.4
const GROUNDED: PackedStringArray = ["tide", "rock", "sylve"]
## The middle of a standing strip over the feet, as a share of its side.
const GROUND_LIFT := 0.4
## How far above its target a falling effect starts.
const FALL_PIXELS := 220.0
## The name leaves once the hit has shown.
const LABEL_SECONDS := 0.8
const LABEL_FONT := 14
const LABEL_ICON := 16
const LABEL_GAP := 2.0

## Under the units: the darkened ground and the auras.
var ground := Control.new()

## element -> {charge, cast, impact}: loaded with the replay, so that the fight loads nothing.
var _strips := {}
var _casts: Array[Dictionary] = []  # {caster, targets, element, side, age, speed, full, still, label}
var _last_full := -INF


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.draw.connect(_draw_ground)
	for element: String in FightEffects.STYLES:
		_strips[element] = {}
		for kind: String in ["charge", "cast", "impact"]:
			_strips[element][kind] = load(STRIPS % [element, kind])
	set_process(false)


## Whether a full cast may start at `fight_time`; taken if it may.
func claim_full(fight_time: float) -> bool:
	if fight_time - _last_full < COOLDOWN:
		return false
	_last_full = fight_time
	return true


## `cast`: {caster (global point of its picture's centre), rect (global rect of its picture), targets ({center, feet (global points),
## boss, friend (of the caster: nothing is thrown at it, the ring of the element closes on it)}), element, side, speed, full, still (reduced motion), name, texture (may be null), boss}.
func play(cast: Dictionary) -> void:
	var entry := cast.duplicate()
	entry["caster"] = cast["caster"] - global_position
	var targets: Array[Dictionary] = []
	for target: Dictionary in cast["targets"]:
		targets.append({"center": target["center"] - global_position,
				"feet": target["feet"] - global_position, "boss": target["boss"],
				"friend": target.get("friend", false)})
	entry["targets"] = targets
	entry["age"] = 0.0
	entry["label"] = _build_label(entry["name"], entry["element"])
	_place_label(entry["label"], Rect2(cast["rect"].position - global_position, cast["rect"].size))
	_casts.append(entry)
	set_process(true)
	_redraw()


## How fast the replay clock runs now.
func time_scale() -> float:
	return SLOW if _casts.any(func(cast: Dictionary) -> bool: return cast["full"]) else 1.0


func is_playing() -> bool:
	return not _casts.is_empty()


func get_casts() -> Array[Dictionary]:
	return _casts


## The names shown now, in the order of the casts.
func get_label_texts() -> Array:
	return get_labels().map(func(label: Control) -> String:
		return label.find_children("*", "Label", true, false)[0].text)


func get_labels() -> Array:
	return _casts.filter(func(cast: Dictionary) -> bool: return cast["label"] != null) \
			.map(func(cast: Dictionary) -> Control: return cast["label"])


## Ends every cast at once (skip to result, new fight).
func clear() -> void:
	for cast in _casts:
		_drop_label(cast)
	_casts.clear()
	_last_full = -INF
	set_process(false)
	_redraw()


func step(delta: float) -> void:
	for cast in _casts:
		cast["age"] += delta * cast["speed"]
		if cast["age"] >= LABEL_SECONDS:
			_drop_label(cast)
	_casts = _casts.filter(func(cast: Dictionary) -> bool: return cast["age"] < LENGTH)
	if _casts.is_empty():
		set_process(false)
	_redraw()


func _process(delta: float) -> void:
	step(delta)


func _redraw() -> void:
	queue_redraw()
	ground.queue_redraw()


func _drop_label(cast: Dictionary) -> void:
	var label: Control = cast["label"]
	if label != null:
		cast["label"] = null
		remove_child(label)
		label.queue_free()


## Just above the caster and inside the screen; under it when another label is already there.
func _place_label(label: Control, caster: Rect2) -> void:
	label.reset_size()
	var box := Rect2(Vector2(caster.get_center().x - label.size.x / 2.0,
			caster.position.y - label.size.y - LABEL_GAP), label.size)
	box.position.x = clampf(box.position.x, 0.0, maxf(size.x - box.size.x, 0.0))
	box.position.y = maxf(box.position.y, 0.0)
	for other: Control in get_labels():
		if other != label and box.intersects(other.get_rect()):
			box.position.y = caster.end.y + LABEL_GAP
	label.position = box.position.round()


func _build_label(text: String, element: String) -> Control:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiPalette.OUTLINE, 0.9)
	style.border_color = _color(element)
	style.set_border_width_all(1)
	style.set_content_margin_all(2)
	style.content_margin_left = 4
	style.content_margin_right = 4
	panel.add_theme_stylebox_override(&"panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.texture = ElementBadge.icon(element, LABEL_ICON)
	icon.visible = icon.texture != null
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var title := Label.new()
	title.text = text
	title.add_theme_font_size_override(&"font_size", LABEL_FONT)
	title.add_theme_color_override(&"font_color", UiPalette.GLOW)
	title.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(title)
	add_child(panel)
	return panel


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
		_draw_rings(cast)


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
			if target["friend"]:
				continue
			if cast["still"]:
				_draw_impact(cast, target, STILL_FRAME, _presence(age))
			elif age >= LANDS:
				var frames := strip(cast["element"], "impact").get_width() / IMPACT_FRAME
				var frame := int((age - LANDS) / IMPACT_SECONDS * frames)
				if frame < frames:
					_draw_impact(cast, target, frame, IMPACT_ALPHA)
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


## Behind the monsters: the power gathers around the caster until its ultimate lands, then around
## the friends it helps.
func _draw_rings(cast: Dictionary) -> void:
	var age: float = cast["age"]
	if age < LANDS and not cast["still"]:
		_draw_ring(cast, cast["caster"], cast["boss"], age / LANDS)
	for target: Dictionary in cast["targets"]:
		if target["friend"] and (cast["still"] or age >= LANDS):
			_draw_ring(cast, target["center"], target["boss"],
					1.0 if cast["still"] else (age - LANDS) / IMPACT_SECONDS, _presence(age))


func _draw_ring(cast: Dictionary, middle: Vector2, boss: bool, share: float,
		alpha := 1.0) -> void:
	var texture := strip(cast["element"], "charge")
	var frames := texture.get_width() / CHARGE_FRAME
	var side := CHARGE_FRAME * (BOSS_FX_SCALE if boss else FX_SCALE)
	ground.draw_texture_rect_region(texture,
			Rect2((middle - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side),
			Rect2(mini(int(share * frames), frames - 1) * CHARGE_FRAME, 0,
			CHARGE_FRAME, CHARGE_FRAME), Color(1, 1, 1, alpha))


## The element on its way: thrown from the caster or falling from above. The strip points up.
func _draw_flight(cast: Dictionary, target: Dictionary, share: float) -> void:
	var to: Vector2 = target["center"]
	var from: Vector2 = cast["caster"]
	if cast["element"] == STRIKING:
		if share < STRIKE_FROM:
			return
		from = target["feet"] - Vector2(0, CAST_FRAME * FX_SCALE / 2.0)
		to = from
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
	if cast["element"] in GROUNDED:
		# The strip stands on its last row, a little below the feet.
		middle.y -= side * GROUND_LIFT
	draw_texture_rect_region(strip(cast["element"], "impact"),
			Rect2((middle - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side),
			Rect2(frame * IMPACT_FRAME, 0, IMPACT_FRAME, IMPACT_FRAME), Color(1, 1, 1, alpha))
