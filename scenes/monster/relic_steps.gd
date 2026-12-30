class_name RelicSteps
extends Control
## The ten steps of a relic (#1010): the ones gained, and the one the next upgrade gives.

const GAP := 4.0

var _plus := 0


func _init() -> void:
	custom_minimum_size = Vector2(0, 10)
	mouse_filter = MOUSE_FILTER_IGNORE


func show_plus(plus: int) -> void:
	_plus = plus
	queue_redraw()


func _draw() -> void:
	var count := PlayerState.RELIC_PLUS_MAX
	var width := (size.x - GAP * (count - 1)) / count
	for i in count:
		var rect := Rect2(i * (width + GAP), 0, width, size.y)
		var color := Color(0, 0, 0, 0.08)
		if i < _plus:
			color = UiPalette.PRIMARY
		elif i == _plus:
			color = UiPalette.GOLD
		draw_rect(rect, color)
		draw_rect(rect, UiPalette.MUTED, false, 2.0)
