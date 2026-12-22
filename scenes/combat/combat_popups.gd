class_name CombatPopups
extends Control
## Floating text over the units of the replay (E8-8, readability E10): ultimate names and the
## amounts of damage, heals and shields. Amounts of one kind landing together are summed, numbers
## on one unit are stacked so they never overlap, and only a few stay alive per unit. A layer of
## its own, so the units never change size. Durations are real seconds at x1. Display only.

enum Style { ULTIMATE, DAMAGE, HARD_HIT, HEAL, SHIELD, BLOCKED }

const SECONDS := 1.0
const RISE_PIXELS := 20.0
## Amounts of one kind closer than this on one unit show as one number.
const MERGE_SECONDS := 0.25
## Numbers alive over one unit; past it the oldest leaves in LEAVE_SECONDS.
const MAX_ALIVE := 3
const MAX_ALIVE_BIG := 5
const LEAVE_SECONDS := 0.15
## Stronger hits and ultimates land bigger, then shrink back.
const PUNCH_SCALE := 1.3
const PUNCH_SECONDS := 0.15
const WIDTH := 64.0
const FONT_SIZE := {Style.ULTIMATE: 16, Style.DAMAGE: UiThemeBuilder.FONT_SIZE_SMALL,
		Style.HARD_HIT: 20, Style.HEAL: 16, Style.SHIELD: 16,
		Style.BLOCKED: UiThemeBuilder.FONT_SIZE_SMALL}
const PUNCHED: Array[Style] = [Style.ULTIMATE, Style.HARD_HIT]
const OUTLINE := 4
const SHIELD_ICON := "stat_def"
const ICON_SIZE := 16.0
## The numbers over a boss: bigger, from its sides, drifting outwards.
const BIG_SCALE := 1.5
const BOSS_SIDE_PIXELS := 80.0
const DRIFT_PIXELS := 24.0


class Entry:
	var label: Label
	var uid: String
	## What is stacked together: a unit, or one side of a boss.
	var lane: String
	var style: Style
	var amount := 0
	var is_amount := false
	var speed := 1.0
	## Seconds before it shows, and seconds since it showed.
	var wait := 0.0
	var age := 0.0
	## Seconds since it showed, not reset by a merge: bounds the merge window.
	var since_first := 0.0
	var start := Vector2.ZERO
	var drift := 0.0
	## Fade left once pushed out by the cap, -1 while it stays.
	var leaving := -1.0


var _popups: Array[Entry] = []
var _still := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	advance(delta)


## Without motion the numbers stay where they land and only fade.
func set_reduce_motion(reduce: bool) -> void:
	_still = reduce


## Pops a name over the point `at` (global) of unit `uid`, after `delay` seconds.
func pop(uid: String, text: String, at: Vector2, style: Style, speed: float,
		delay: float = 0.0, big: bool = false) -> Label:
	var popup := _add(uid, uid, style, speed, delay, big)
	popup.label.text = text
	_place(popup, at, 0.0)
	return popup.label


## Pops an amount over unit `uid`, or adds it to the one of the same kind that just landed there.
## `big` over a boss.
func pop_amount(uid: String, amount: int, at: Vector2, style: Style, speed: float,
		delay: float = 0.0, big: bool = false) -> Label:
	var wait := delay / speed
	for other in _popups:
		if other.is_amount and other.uid == uid and other.style == style and other.leaving < 0.0 \
				and absf((wait - other.wait) + other.since_first) <= MERGE_SECONDS / speed:
			other.amount += amount
			# Stays as long as a new one.
			other.age = minf(other.age, 0.0)
			other.label.text = _amount_text(style, other.amount)
			_fit(other)
			_layout()
			return other.label
	var side := 0
	if big:
		side = -1 if _amounts(uid).size() % 2 == 0 else 1
	var popup := _add(uid, "%s/%d" % [uid, side], style, speed, delay, big)
	popup.is_amount = true
	popup.amount = amount
	popup.label.text = _amount_text(style, amount)
	if style in [Style.SHIELD, Style.BLOCKED]:
		_add_shield_icon(popup.label)
	popup.drift = side * DRIFT_PIXELS
	_place(popup, at, side * BOSS_SIDE_PIXELS)
	var staying := _amounts(uid)
	for i in staying.size() - (MAX_ALIVE_BIG if big else MAX_ALIVE):
		staying[i].leaving = LEAVE_SECONDS / speed
	return popup.label


## Moves every popup `delta` real seconds forward.
func advance(delta: float) -> void:
	for popup: Entry in _popups.duplicate():
		if popup.wait > 0.0:
			popup.wait -= delta
			if popup.wait > 0.0:
				continue
			popup.age = -popup.wait
			popup.since_first = popup.age
			popup.wait = 0.0
		else:
			popup.age += delta
			popup.since_first += delta
		if popup.leaving >= 0.0:
			popup.leaving = maxf(popup.leaving - delta, 0.0)
		if _progress(popup) >= 1.0 or popup.leaving == 0.0:
			_popups.erase(popup)
			popup.label.queue_free()
	_layout()


## Removes every popup at once.
func clear() -> void:
	for popup in _popups:
		popup.label.queue_free()
		remove_child(popup.label)
	_popups.clear()


func get_popups() -> Array:
	return _popups.map(func(popup: Entry) -> Label: return popup.label)


## The amounts over `uid` that are not on their way out, oldest first.
func _amounts(uid: String) -> Array[Entry]:
	return _popups.filter(func(popup: Entry) -> bool:
		return popup.is_amount and popup.uid == uid and popup.leaving < 0.0)


func _add(uid: String, lane: String, style: Style, speed: float, delay: float,
		big: bool) -> Entry:
	var popup := Entry.new()
	popup.uid = uid
	popup.lane = lane
	popup.style = style
	popup.speed = speed
	popup.wait = delay / speed
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",
			roundi(FONT_SIZE[style] * (BIG_SCALE if big else 1.0)))
	label.add_theme_color_override("font_color", _color(style))
	# Dark text gets a light edge, light text a dark one.
	label.add_theme_color_override("font_outline_color",
			UiPalette.TEXT if style in [Style.HEAL, Style.SHIELD] else UiPalette.BACKGROUND)
	label.add_theme_constant_override("outline_size", OUTLINE)
	add_child(label)
	popup.label = label
	_popups.append(popup)
	return popup


## Sizes the label around its text, measured from the font: its own minimum size is not up to
## date yet.
func _fit(popup: Entry) -> void:
	var label := popup.label
	var font_size := label.get_theme_font_size("font_size")
	var text_size := label.get_theme_font("font").get_string_size(label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var center := label.position.x + label.size.x / 2.0
	label.size = Vector2(maxf(WIDTH, text_size.x + 2.0 * OUTLINE), text_size.y)
	label.pivot_offset = label.size / 2.0
	label.position.x = center - label.size.x / 2.0
	for icon: Control in label.get_children():
		icon.position = Vector2((label.size.x - text_size.x) / 2.0 - ICON_SIZE - 1.0,
				(label.size.y - ICON_SIZE) / 2.0)


func _place(popup: Entry, at: Vector2, side_offset: float) -> void:
	_fit(popup)
	popup.start = at - global_position - popup.label.size / 2.0 + Vector2(side_offset, 0.0)
	_layout()


## Rise, drift, punch and fade of each popup; in one lane the older ones are pushed up by the
## newer ones, so they never overlap.
func _layout() -> void:
	var tops := {}  # lane -> top of the popup below
	for i in range(_popups.size() - 1, -1, -1):
		var popup := _popups[i]
		var label := popup.label
		var progress := 0.0 if _still else _progress(popup)
		var place := popup.start + Vector2(popup.drift * progress, -RISE_PIXELS * progress)
		if tops.has(popup.lane):
			place.y = minf(place.y, tops[popup.lane] - label.size.y)
		tops[popup.lane] = place.y
		# Never cut by the sides or the top of the screen.
		place.x = clampf(place.x, 0.0, maxf(size.x - label.size.x, 0.0))
		place.y = maxf(place.y, 0.0)
		label.position = place
		var punch := 0.0
		if popup.style in PUNCHED and not _still:
			punch = clampf(1.0 - popup.age * popup.speed / PUNCH_SECONDS, 0.0, 1.0)
		label.scale = Vector2.ONE * lerpf(1.0, PUNCH_SCALE, punch)
		# Fades during the second half of its life.
		var alpha := clampf(2.0 * (1.0 - _progress(popup)), 0.0, 1.0)
		if popup.leaving >= 0.0:
			alpha = minf(alpha, popup.leaving * popup.speed / LEAVE_SECONDS)
		label.modulate.a = 0.0 if popup.wait > 0.0 else alpha


static func _progress(popup: Entry) -> float:
	return clampf(popup.age * popup.speed / SECONDS, 0.0, 1.0)


static func _amount_text(style: Style, amount: int) -> String:
	match style:
		Style.HEAL:
			return "+%d" % amount
		Style.SHIELD, Style.BLOCKED:
			return "%d" % amount
	return "-%d" % amount


static func _add_shield_icon(label: Label) -> void:
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(SHIELD_ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(ICON_SIZE, ICON_SIZE)
	label.add_child(icon)


static func _color(style: Style) -> Color:
	match style:
		Style.ULTIMATE:
			return UiPalette.GLOW
		Style.HARD_HIT:
			return UiPalette.POPUP_HARD_HIT
		Style.HEAL:
			return UiPalette.HP
		Style.SHIELD:
			return UiPalette.POPUP_SHIELD
		Style.BLOCKED:
			return UiPalette.TEXT_DIM
	return UiPalette.TEXT
