class_name Boot
extends Control
## The first screen of the game (E10-48): the studio icon the boot splash showed stays on screen,
## "Mistling Studio" fades in under it, then everything fades into the game title, then `Main`
## loads. A tap skips. Display only.

const STUDIO_SECONDS := 1.5
const TITLE_SECONDS := 1.2
const FADE := 0.4
const ICON_SIZE := 256.0
const TITLE_SIZE := 48

## The scene to load once the intro is over.
var next_scene := "res://scenes/main.tscn"
## Loads `next_scene`; swappable in tests.
var load_next: Callable = func() -> void:
	get_tree().change_scene_to_file(next_scene)
## Playback speed, 1 in the game.
var speed := 1.0

var _icon := TextureRect.new()
var _studio := Label.new()
var _title := Label.new()
var _tween: Tween
var _done := false


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = UiPalette.BACKGROUND
	background.set_anchors_preset(PRESET_FULL_RECT)
	add_child(background)
	_icon.texture = load("res://assets/branding/splash.png")
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.set_anchors_preset(PRESET_CENTER)
	_icon.offset_left = -ICON_SIZE / 2.0
	_icon.offset_right = ICON_SIZE / 2.0
	_icon.offset_top = -ICON_SIZE / 2.0 - 24.0
	_icon.offset_bottom = ICON_SIZE / 2.0 - 24.0
	add_child(_icon)
	_studio.theme_type_variation = &"TitleLabel"
	_studio.text = "Mistling Studio"
	_studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_studio.set_anchors_preset(PRESET_CENTER)
	_studio.offset_left = -ICON_SIZE
	_studio.offset_right = ICON_SIZE
	_studio.offset_top = ICON_SIZE / 2.0
	_studio.offset_bottom = ICON_SIZE / 2.0 + 40.0
	_studio.modulate.a = 0.0
	add_child(_studio)
	_title.theme_type_variation = &"TitleLabel"
	_title.text = "Mythlings"
	_title.add_theme_font_size_override("font_size", TITLE_SIZE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(PRESET_FULL_RECT)
	_title.modulate.a = 0.0
	add_child(_title)


func _ready() -> void:
	_tween = create_tween()
	_tween.set_speed_scale(speed)
	if Motion.is_reduced():
		_tween.tween_interval(STUDIO_SECONDS)
		_tween.tween_callback(_show_title)
		_tween.tween_interval(TITLE_SECONDS)
	else:
		_tween.tween_property(_studio, "modulate:a", 1.0, FADE)
		_tween.tween_interval(STUDIO_SECONDS - 2.0 * FADE)
		_tween.tween_property(self, "modulate:a", 0.0, FADE)
		_tween.tween_callback(_show_title)
		_tween.tween_property(self, "modulate:a", 1.0, FADE)
		_tween.tween_interval(TITLE_SECONDS - 2.0 * FADE)
		_tween.tween_property(self, "modulate:a", 0.0, FADE)
	_tween.tween_callback(_finish)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed \
			or event is InputEventMouseButton and event.pressed \
			or event is InputEventKey and event.pressed:
		skip()


## Leaves the intro at once.
func skip() -> void:
	if _tween:
		_tween.kill()
	_finish()


func is_done() -> bool:
	return _done


func get_title_label() -> Label:
	return _title


func get_studio_label() -> Label:
	return _studio


func _show_title() -> void:
	_icon.hide()
	_studio.hide()
	_title.modulate.a = 1.0


func _finish() -> void:
	if _done:
		return
	_done = true
	load_next.call()
