class_name ElementTriangle
extends Control
## One triangle of the element chart (E10-36): three element icons at the corners and an arrow from
## each element to the one it is strong against. Tap an icon to light its two arrows. Display only.

signal element_tapped(element: String)

const SIZE := Vector2(150, 132)
const ICON := 32
## Corners: top, bottom right, bottom left, so the cycle reads clockwise.
const CORNERS: Array[Vector2] = [Vector2(75, 24), Vector2(126, 108), Vector2(24, 108)]
const GAP := 22.0
const ARROW := Color(UiPalette.TEXT_DIM, 0.55)
const STRONG := UiPalette.GOLD
const WEAK := UiPalette.DANGER
const HEAD := 8.0

var _cycle: Array[String] = []
var _lit := ""
var _buttons := {}  # element -> Button


## `cycle`: the elements in the order each one is strong against the next.
func show_cycle(cycle: Array[String]) -> void:
	_cycle = cycle
	for button: Button in _buttons.values():
		button.queue_free()
	_buttons.clear()
	for i in cycle.size():
		var element := cycle[i]
		var button := Button.new()
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.custom_minimum_size = Vector2.ONE * 48.0
		button.size = Vector2.ONE * 48.0
		button.position = CORNERS[i] - button.size / 2.0
		button.pressed.connect(element_tapped.emit.bind(element))
		var badge := ElementBadge.new()
		badge.element_id = element
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.custom_minimum_size = Vector2.ONE * ICON
		badge.set_anchors_preset(Control.PRESET_CENTER)
		badge.offset_left = -ICON / 2.0
		badge.offset_right = ICON / 2.0
		badge.offset_top = -ICON / 2.0
		badge.offset_bottom = ICON / 2.0
		button.add_child(badge)
		add_child(button)
		_buttons[element] = button
	custom_minimum_size = SIZE
	queue_redraw()


## Lights the arrow from `element` and the one into it; "" lights none.
func highlight(element: String) -> void:
	_lit = element
	queue_redraw()


func get_highlighted() -> String:
	return _lit


func get_button(element: String) -> Button:
	return _buttons.get(element)


## Every arrow as {from, to, state}: "strong" leaves the lit element, "weak" enters it, else "".
func arrows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in _cycle.size():
		var from := _cycle[i]
		var to := _cycle[(i + 1) % _cycle.size()]
		var state := ""
		if _lit != "":
			state = "strong" if from == _lit else "weak" if to == _lit else ""
		result.append({"from": from, "to": to, "state": state})
	return result


func _draw() -> void:
	for arrow in arrows():
		var a := CORNERS[_cycle.find(arrow["from"])]
		var b := CORNERS[_cycle.find(arrow["to"])]
		var way := (b - a).normalized()
		var color := ARROW
		var width := 2.0
		match arrow["state"]:
			"strong":
				color = STRONG
				width = 4.0
			"weak":
				color = WEAK
				width = 4.0
		var start := a + way * GAP
		var end := b - way * GAP
		draw_line(start, end - way * HEAD * 0.5, color, width)
		var side := way.orthogonal()
		draw_colored_polygon(PackedVector2Array([end, end - way * HEAD * 1.4 + side * HEAD * 0.7,
				end - way * HEAD * 1.4 - side * HEAD * 0.7]), color)
	if _lit != "" and _cycle.has(_lit):
		draw_arc(CORNERS[_cycle.find(_lit)], ICON * 0.5 + 4.0, 0.0, TAU, 24, STRONG, 2.0)
