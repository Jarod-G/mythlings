class_name CalendarCell
extends PanelContainer
## One day of the login calendar: its number and, on days with awakening shards, how many.
## A day already reached is filled. Display only.

const SIZE := Vector2(40, 40)

var _label := Label.new()


func _init() -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_label.theme_type_variation = &"SmallLabel"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_constant_override("line_spacing", 0)
	add_child(_label)


func show_day(day: int, shards: int, done: bool) -> void:
	_label.text = str(day) if shards == 0 else "%d\n+%d" % [day, shards]
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PRIMARY if done else UiPalette.PANEL
	add_theme_stylebox_override("panel", box)
	_label.add_theme_color_override("font_color",
			UiPalette.PRIMARY_TEXT if done else UiPalette.TEXT)
