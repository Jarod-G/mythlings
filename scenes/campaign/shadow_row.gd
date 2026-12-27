class_name ShadowRow
extends Button
## A region to come on the region chooser (#905): its shadow in the Mist, "? ? ?" and one line. No
## name, no number; a tap only makes the picture tremble and the Fox speak. Display only: it is no
## region of the campaign.

const PICTURE := "res://assets/sprites/ambiance/mist_%s.png"
const SIZE := Vector2(336, 112)
const FOG_ALPHA := 0.15
## Share of the width the dark under the text reaches: the picture stands out past it.
const SHADE_END := 0.45
const TREMBLE_PIXELS := 3.0
const TREMBLE_SECONDS := 0.06
const TREMBLES := 4

var _art := TextureRect.new()
var _line := Label.new()
var _tween: Tween


func _init(picture: String) -> void:
	custom_minimum_size = SIZE
	clip_contents = true
	theme_type_variation = &"CardButton"
	mouse_filter = MOUSE_FILTER_PASS
	_art.texture = load(PICTURE % picture)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.mouse_filter = MOUSE_FILTER_IGNORE
	_art.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 3)
	add_child(_art)
	var fog := FogLayers.new()
	fog.modulate.a = FOG_ALPHA
	fog.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 3)
	add_child(fog)
	var shade := RegionChooser.shade(SHADE_END)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 3)
	add_child(shade)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 4)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
	add_child(column)
	var title := Label.new()
	title.text = tr(Campaign.HIDDEN_REGION_KEY)
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", 20)
	column.add_child(title)
	_line.theme_type_variation = &"SmallLabel"
	column.add_child(_line)
	pressed.connect(_on_pressed)


func show_line(text: String) -> void:
	_line.text = text


func get_row_text() -> String:
	return "%s\n%s" % [tr(Campaign.HIDDEN_REGION_KEY), _line.text]


func is_trembling() -> bool:
	return _tween != null and _tween.is_running()


func _on_pressed() -> void:
	Toast.show_on(Toast.host_of(self), tr("monster.ember_fox.shadow"))
	if Motion.is_reduced() or is_trembling():
		return
	var home := _art.position.x
	_tween = create_tween()
	for i in TREMBLES:
		var side := TREMBLE_PIXELS if i % 2 == 0 else -TREMBLE_PIXELS
		_tween.tween_property(_art, "position:x", home + side, TREMBLE_SECONDS)
	_tween.tween_property(_art, "position:x", home, TREMBLE_SECONDS)
