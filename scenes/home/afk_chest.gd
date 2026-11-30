class_name AfkChest
extends Button
## The chest of the AFK gains on Home (E10-13, E10-16): a little chest standing in the scene. When
## there is something to collect it gapes on its gold, glows, wiggles and shows a red "!", with the
## gold waiting on a pill. It bounces when the coins of the idle battle land in it. Display only:
## the gains come from `Expeditions`.

const BADGE_SIZE := 24.0
## Side of one pixel of the masks below.
const PIXEL := 4.0
const COLUMNS := 14
## Bottom of the drawn chest, from the top of the button.
const FEET := 52.0
## Where the coins go in, from the top left corner.
const MOUTH := Vector2(32, 24)
const PILL_HEIGHT := 18.0
const BOUNCE_SECONDS := 0.25
const BOUNCE := 0.18
const WIGGLE_PERIOD := 1.6
const WIGGLE_SECONDS := 0.5
const WIGGLE_ANGLE := 0.12
const WOOD := Color("8a5030")
## One letter a pixel: k outline, w wood, g metal, y gold, p blush.
const CLOSED: Array[String] = [
	"...kkkkkkkk...",
	".kkwwwggwwwkk.",
	".kwwwwggwwwwk.",
	"kwwwwwggwwwwwk",
	"kkkkkkkkkkkkkk",
	"kgwwwgyygwwwgk",
	"kgwkwgkkgwkwgk",
	"kgpwwgyygwwpgk",
	"kgwwwwggwwwwgk",
	"kggggggggggggk",
	".kkkkkkkkkkkk.",
]
const OPEN: Array[String] = [
	".kkkkkkkkkkkk.",
	".kwwwwggwwwwk.",
	"kwwwwwggwwwwwk",
	"kkkkkkkkkkkkkk",
	"kyyyyyyyyyyyyk",
	"kkkkkkkkkkkkkk",
	"kgwwwgyygwwwgk",
	"kgwkwgkkgwkwgk",
	"kgpwwgyygwwpgk",
	"kgwwwwggwwwwgk",
	"kggggggggggggk",
	".kkkkkkkkkkkk.",
]

var _badge := Badge.new()
var _pill := Label.new()
var _claimable := false
var _time := 0.0
var _bounce_left := 0.0


func _init() -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.GOLD
	box.border_color = UiPalette.OUTLINE
	box.set_border_width_all(1)
	box.set_corner_radius_all(int(PILL_HEIGHT / 2.0))
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	_pill.add_theme_stylebox_override("normal", box)
	_pill.add_theme_color_override("font_color", UiPalette.PRIMARY_TEXT)
	_pill.add_theme_constant_override("outline_size", 0)
	_pill.theme_type_variation = &"SmallLabel"
	_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pill.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_pill.grow_horizontal = GROW_DIRECTION_BOTH
	_pill.offset_top = -PILL_HEIGHT
	_pill.hide()
	add_child(_pill)
	_badge.show_alert()
	_badge.hide()
	_badge.set_anchors_preset(PRESET_TOP_RIGHT)
	_badge.offset_left = -BADGE_SIZE
	_badge.offset_top = -8.0
	add_child(_badge)
	set_process(false)


## `gains` as `Expeditions.pending` returns them.
func show_gains(gains: Dictionary) -> void:
	_claimable = not Expeditions.is_nothing(gains)
	_pill.text = NumberFormat.compact(gains["gold"])
	_pill.visible = _claimable
	_badge.visible = _claimable
	_update_process()
	queue_redraw()


func is_claimable() -> bool:
	return _claimable


## The gold on the pill, "" when it is hidden.
func get_amount_text() -> String:
	return _pill.text if _pill.visible else ""


## A coin landed.
func bounce() -> void:
	_bounce_left = BOUNCE_SECONDS
	_update_process()


func is_bouncing() -> bool:
	return _bounce_left > 0.0


func _process(delta: float) -> void:
	_time += delta
	_bounce_left = maxf(_bounce_left - delta, 0.0)
	_update_process()
	queue_redraw()


## Still unless there is something to move.
func _update_process() -> void:
	set_process(_claimable or _bounce_left > 0.0)


func _draw() -> void:
	var base := Vector2(size.x / 2.0, FEET)
	if _claimable:
		var pulse := 3.0 * sin(_time * 4.0)
		for radius: float in [36.0, 26.0]:
			draw_circle(base + Vector2(0, -24), radius + pulse, Color(UiPalette.GOLD, 0.14))
	draw_rect(Rect2(base + Vector2(-26, -2), Vector2(52, 4)), Color(0, 0, 0, 0.35))
	var angle := 0.0
	var phase := fmod(_time, WIGGLE_PERIOD)
	if _claimable and phase < WIGGLE_SECONDS:
		angle = sin(phase / WIGGLE_SECONDS * TAU * 2.0) * WIGGLE_ANGLE
	var squash := sin(_bounce_left / BOUNCE_SECONDS * PI) * BOUNCE
	if get_draw_mode() == DRAW_PRESSED:
		squash = BOUNCE
	# Around the feet, so that it stays on the ground.
	draw_set_transform(base, angle, Vector2(1.0 + squash, 1.0 - squash))
	var mask := OPEN if _claimable else CLOSED
	var colors := {"k": UiPalette.OUTLINE, "w": WOOD, "g": UiPalette.FRAME, "y": UiPalette.GOLD,
			"p": UiPalette.DANGER}
	var corner := Vector2(-COLUMNS * PIXEL / 2.0, -mask.size() * PIXEL)
	for row in mask.size():
		for column in COLUMNS:
			var letter := mask[row][column]
			if colors.has(letter):
				draw_rect(Rect2(corner + Vector2(column, row) * PIXEL, Vector2(PIXEL, PIXEL)),
						colors[letter])
	draw_set_transform(Vector2.ZERO)
