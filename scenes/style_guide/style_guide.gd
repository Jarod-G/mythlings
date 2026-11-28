extends Control
## Dev-only preview of the style guide: palette, element colors, fonts, buttons, bars.
## Run it with: godot res://scenes/style_guide/style_guide.tscn
## Add `-- --screenshot=<path.png>` to save a capture and quit.

const PLACEHOLDER_SCENE := preload("res://ui/components/monster_placeholder.tscn")

@onready var _elements: GridContainer = %Elements
@onready var _placeholders: GridContainer = %Placeholders
@onready var _ui_colors: GridContainer = %UiColors


func _ready() -> void:
	RenderingServer.set_default_clear_color(UiPalette.BACKGROUND)
	for element_id in UiPalette.ELEMENTS:
		_elements.add_child(_swatch(element_id, UiPalette.element(element_id)))
	var i := 0
	for element_id in UiPalette.ELEMENTS:
		var placeholder: MonsterPlaceholder = PLACEHOLDER_SCENE.instantiate()
		placeholder.element_id = element_id
		_placeholders.add_child(placeholder)
		# Sample values only, to show the bars.
		placeholder.set_hp(8 - i, 8)
		placeholder.set_energy(i, 7)
		i += 1
	for key in UiPalette.UI:
		_ui_colors.add_child(_swatch(key, UiPalette.UI[key]))
	_save_screenshot_if_asked()


func _swatch(label_text: String, color: Color) -> Control:
	var box := VBoxContainer.new()
	var rect := ColorRect.new()
	rect.color = color
	rect.custom_minimum_size = Vector2(32, 24)
	box.add_child(rect)
	var label := Label.new()
	label.theme_type_variation = &"SmallLabel"
	label.text = label_text
	box.add_child(label)
	return box


func _save_screenshot_if_asked() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--screenshot="))
			get_tree().quit()
