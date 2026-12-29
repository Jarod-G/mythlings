class_name BlurredLine
extends Control
## A line of page 1 not yet readable: its words smeared. Display only.

const FONT_SIZE := 16
const SPREAD := 3.5
const INK := Color(0.29, 0.18, 0.1, 0.06)

var _words := ""


func _init(words: String = "") -> void:
	_words = words
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 24.0


func get_words() -> String:
	return _words


func _draw() -> void:
	var font := get_theme_default_font()
	for x in range(-2, 3):
		for y in range(-2, 3):
			draw_string(font, Vector2(x, y * 0.7) * SPREAD + Vector2(2.0 * SPREAD, 17.0), _words,
					HORIZONTAL_ALIGNMENT_LEFT, size.x - 4.0 * SPREAD, FONT_SIZE, INK)
