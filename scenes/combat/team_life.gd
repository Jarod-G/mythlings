class_name TeamLife
extends Control
## The total life of one team on the top line of a fight (#858): its name over a bar that follows
## the hits, a pale trail catching up behind.

const BAR_HEIGHT := 12.0
const TRAIL_SECONDS := 0.5
const TRAIL_DELAY := 0.25
const FILL := {"player": Color("6fbf5a"), "enemy": Color("c8485a")}
const BACK := Color("241a16")
const EDGE := Color("120c0a")
const TRAIL := Color("f4e3c1")

var ratio := 1.0
var trail := 1.0

var _fill: Color
var _name := Label.new()
var _tween: Tween


func _init(side: String = "player") -> void:
	_fill = FILL[side]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(48, 46)
	_name.theme_type_variation = &"SmallLabel"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(_name)


func set_title(text: String) -> void:
	_name.text = text


func get_title() -> String:
	return _name.text


## `share` of the maximum HP, 0 to 1. With `animate`, the trail catches up after a moment.
func set_ratio(share: float, animate: bool) -> void:
	share = clampf(share, 0.0, 1.0)
	if share == ratio:
		if not animate:
			_settle()
		return
	ratio = share
	if _tween:
		_tween.kill()
	queue_redraw()
	if not animate or share > trail or Motion.is_reduced() or not is_inside_tree():
		_settle()
		return
	_tween = create_tween()
	_tween.tween_interval(TRAIL_DELAY)
	_tween.tween_method(_set_trail, trail, share, TRAIL_SECONDS)


func _settle() -> void:
	if _tween:
		_tween.kill()
	_set_trail(ratio)


func _set_trail(value: float) -> void:
	trail = value
	queue_redraw()


func _draw() -> void:
	var bar := Rect2(0, size.y - BAR_HEIGHT - 6.0, size.x, BAR_HEIGHT)
	draw_rect(bar.grow(2.0), EDGE)
	draw_rect(bar, BACK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * trail, bar.size.y)), TRAIL)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), _fill)
