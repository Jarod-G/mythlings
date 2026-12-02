class_name TouchTheme
extends RefCounted
## No hover look on a touch screen (E10-37): a finger leaves no pointer behind, so a hovered style
## would stay on whatever it last touched. Every themed control then shows its normal style while
## hovered and its pressed style while selected and hovered. Display only.

## Style and color of each hover state, and the one it must look like.
const STYLES := {"hover": "normal", "hover_pressed": "pressed"}
const COLORS := {"font_hover_color": "font_color", "font_hover_pressed_color": "font_pressed_color"}


static func is_touch_device() -> bool:
	return DisplayServer.is_touchscreen_available()


## Makes the hover states of `theme` look like the normal ones, for every type that has both.
## Idempotent. Returns how many styles and colors changed.
static func flatten_hover(theme: Theme) -> int:
	var changed := 0
	for type in theme.get_type_list():
		for hover: String in STYLES:
			var plain: String = STYLES[hover]
			if theme.has_stylebox(hover, type) and theme.has_stylebox(plain, type) \
					and theme.get_stylebox(hover, type) != theme.get_stylebox(plain, type):
				theme.set_stylebox(hover, type, theme.get_stylebox(plain, type))
				changed += 1
		for hover: String in COLORS:
			var plain: String = COLORS[hover]
			if theme.has_color(hover, type) and theme.has_color(plain, type) \
					and theme.get_color(hover, type) != theme.get_color(plain, type):
				theme.set_color(hover, type, theme.get_color(plain, type))
				changed += 1
	return changed
