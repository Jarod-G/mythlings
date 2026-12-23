class_name AfkChest
extends CampEntry
## The chest of the AFK gains on Home (E10-13, E10-16, #857): the chest of the camp with its "Coffre"
## tag. When there is something to collect it glows, shows the gold waiting on a pill and a red "!"
## on its tag. It bounces when a coin falls back into it. Display only: the gains come from
## `Expeditions`.

const PILL_HEIGHT := 18.0
const BOUNCE_SECONDS := 0.25
const BOUNCE := 0.18

var _badge := Badge.new()
var _pill := Label.new()
var _claimable := false
var _bounce_left := 0.0


func _init() -> void:
	super()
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
	_pill.grow_horizontal = GROW_DIRECTION_BOTH
	_pill.hide()
	add_child(_pill)
	_badge.show_alert()
	_badge.hide()
	pin_badge(_badge)
	set_process(false)


func move_to(origin: Vector2) -> void:
	super(origin)
	var object := object_rect()
	_pill.position = Vector2(object.get_center().x - _pill.size.x / 2.0,
			object.position.y - PILL_HEIGHT)


## `gains` as `Expeditions.pending` returns them.
func show_gains(gains: Dictionary) -> void:
	_claimable = not Expeditions.is_nothing(gains)
	_pill.text = NumberFormat.compact(gains["gold"])
	_pill.visible = _claimable
	_pill.reset_size()
	_pill.position.x = object_rect().get_center().x - _pill.size.x / 2.0
	_badge.visible = _claimable
	queue_redraw()


func is_claimable() -> bool:
	return _claimable


## The gold on the pill, "" when it is hidden.
func get_amount_text() -> String:
	return _pill.text if _pill.visible else ""


## A coin fell back in.
func bounce() -> void:
	_bounce_left = BOUNCE_SECONDS
	set_process(true)


func is_bouncing() -> bool:
	return _bounce_left > 0.0


func _process(delta: float) -> void:
	_bounce_left = maxf(_bounce_left - delta, 0.0)
	set_process(_bounce_left > 0.0)
	queue_redraw()


## A glow on the chest while it has something: it swells when a coin falls in.
func _draw() -> void:
	if not _claimable:
		return
	var at := object_rect().get_center()
	var swell := 1.0 + sin(_bounce_left / BOUNCE_SECONDS * PI) * BOUNCE
	for radius: float in [30.0, 20.0]:
		draw_circle(at, radius * swell, Color(UiPalette.GOLD, 0.14))
