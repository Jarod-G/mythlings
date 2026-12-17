class_name CombatPopups
extends Control
## Floating text over the units of the replay (E8-8): skill names and the amounts of damage, heals
## and shields. Each rises and fades; several on one unit are spread out. A layer of its own, so
## the units never change size. Durations are real seconds at x1. Display only.

enum Style { ATTACK, ULTIMATE, DAMAGE, HARD_HIT, HEAL, SHIELD }

const SECONDS := 1.0
const RISE_PIXELS := 20.0
## Stronger hits and ultimates land bigger, then shrink back.
const PUNCH_SCALE := 1.6
const PUNCH_SECONDS := 0.15
const WIDTH := 100.0
## The places taken in turn by the popups alive on one unit.
const SPREAD: Array[Vector2] = [Vector2.ZERO, Vector2(-22, -12), Vector2(22, -12),
		Vector2(0, -24), Vector2(-22, 12), Vector2(22, 12)]
const FONT_SIZE := {Style.ATTACK: UiThemeBuilder.FONT_SIZE_SMALL, Style.ULTIMATE: 16, Style.DAMAGE: 16, Style.HARD_HIT: 20,
		Style.HEAL: 16, Style.SHIELD: 16}
const PUNCHED: Array[Style] = [Style.ULTIMATE, Style.HARD_HIT]
const OUTLINE := 4
## The numbers over a boss.
const BIG_SCALE := 1.5
const BIG_SPREAD := 2.2

var _alive := {}  # Label -> unit uid


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Pops `text` over the point `at` (global) of unit `uid`, after `delay` seconds; `big` over a boss.
func pop(uid: String, text: String, at: Vector2, style: Style, speed: float,
		delay: float = 0.0, big: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font_size := roundi(FONT_SIZE[style] * (BIG_SCALE if big else 1.0))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", _color(style))
	# Dark text gets a light edge, light text a dark one.
	label.add_theme_color_override("font_outline_color",
			UiPalette.TEXT if style in [Style.HEAL, Style.SHIELD] else UiPalette.BACKGROUND)
	label.add_theme_constant_override("outline_size", OUTLINE)
	add_child(label)
	# Measured from the font: the label's own minimum size is not up to date yet.
	var font := label.get_theme_font("font")
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	label.size = Vector2(maxf(WIDTH, text_size.x + 2.0 * OUTLINE), text_size.y)
	label.pivot_offset = label.size / 2.0
	var start := at - global_position - label.size / 2.0 + SPREAD[_count(uid) % SPREAD.size()] * (BIG_SPREAD if big else 1.0)
	# Never cut by the side of the screen.
	start.x = clampf(start.x, 0.0, maxf(size.x - label.size.x, 0.0))
	label.position = start
	_alive[label] = uid
	_animate(label, style, speed, delay)
	return label


## Removes every popup at once.
func clear() -> void:
	for label: Label in _alive:
		label.queue_free()
		remove_child(label)
	_alive.clear()


func get_popups() -> Array:
	return _alive.keys()


func _count(uid: String) -> int:
	return _alive.values().count(uid)


func _animate(label: Label, style: Style, speed: float, delay: float) -> void:
	var tween := label.create_tween()
	if delay > 0.0:
		label.modulate.a = 0.0
		tween.tween_interval(delay / speed)
		tween.tween_callback(func() -> void: label.modulate.a = 1.0)
	if style in PUNCHED:
		label.scale = Vector2.ONE * PUNCH_SCALE
		tween.tween_property(label, "scale", Vector2.ONE, PUNCH_SECONDS / speed)
	tween.tween_property(label, "position:y", label.position.y - RISE_PIXELS, SECONDS / speed)
	# Fades during the second half of the rise.
	tween.parallel().tween_property(label, "modulate:a", 0.0, SECONDS / speed / 2.0) \
			.set_delay(SECONDS / speed / 2.0)
	tween.tween_callback(_remove.bind(label))


func _remove(label: Label) -> void:
	_alive.erase(label)
	label.queue_free()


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
		Style.ATTACK:
			return UiPalette.TEXT_DIM
	return UiPalette.TEXT
