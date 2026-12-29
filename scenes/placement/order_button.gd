class_name OrderButton
extends Button
## One order of the orders sheet (E2-5): an icon with a word under it. A tap chooses it; holding it shows its
## detail without choosing it (GDD §8: icons, details on long press). Display only.

signal chosen(button: OrderButton)
signal long_pressed(button: OrderButton)

const ICON_PATH := "res://assets/sprites/icon_order_%s.png"
const SIZE := Vector2(70, 72)
## 16 px icons drawn at an integer scale.
const ICON_WIDTH := 32
const FONT_SIZE := 12
const THEME := "res://ui/themes/main_theme.tres"
const LONG_PRESS_SECONDS := 0.4

## C1 order key ("target" or "ultimate") and value.
var key := ""
var value := ""

var _timer := Timer.new()
var _held := false  # the current press already was a long press


func _init(order_key: String = "", order_value: String = "") -> void:
	key = order_key
	value = order_value
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	icon = load(ICON_PATH % order_value) if ResourceLoader.exists(ICON_PATH % order_value) else null
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_constant_override("icon_max_width", ICON_WIDTH)
	expand_icon = true
	vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	text = "ui.order.%s.short" % order_value
	add_theme_font_size_override("font_size", FONT_SIZE)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	size_flags_horizontal = SIZE_EXPAND_FILL
	# The selected order keeps the reading font: the pixel one of the title font is too wide.
	add_theme_font_override("font", (load(THEME) as Theme).default_font)
	_timer.one_shot = true
	_timer.wait_time = LONG_PRESS_SECONDS
	_timer.timeout.connect(_on_held)
	add_child(_timer)
	button_down.connect(_on_down)
	button_up.connect(_timer.stop)
	pressed.connect(_on_pressed)


func set_selected(selected: bool) -> void:
	theme_type_variation = &"SelectedButton" if selected else &""


func _on_down() -> void:
	_held = false
	if is_inside_tree():
		_timer.start()


func _on_held() -> void:
	_held = true
	long_pressed.emit(self)


func _on_pressed() -> void:
	_timer.stop()
	if not _held:
		chosen.emit(self)
	_held = false
