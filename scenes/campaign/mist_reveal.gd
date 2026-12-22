class_name MistReveal
extends Control
## The Mist lifting from a region reached (#807), once: it opens from the middle with a dithered
## edge over the map, the name shows, the Storyteller says a line, "Explorer". A tap skips the
## opening. A plain fade with reduced motion. Display only.

signal finished

const SECONDS := 2.0
const DITHER_WIDTH := 90.0
const DITHER := """shader_type canvas_item;
uniform float radius = 0.0;
uniform vec2 middle = vec2(180.0, 320.0);
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 cell = floor(at / 3.0);
	float dither = fract(dot(mod(cell, 4.0), vec2(0.25, 0.4375)));
	if (distance(cell * 3.0, middle) < radius + (dither - 0.5) * 90.0) {
		discard;
	}
}"""

var _fog := FogLayers.new()
var _material := ShaderMaterial.new()
var _kicker := Label.new()
var _name := Label.new()
var _line := Label.new()
var _explore := Button.new()
var _tween: Tween


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	var shader := Shader.new()
	shader.code = DITHER
	_material.shader = shader
	_fog.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_fog)
	var heading := PanelContainer.new()
	heading.theme_type_variation = &"Card"
	heading.set_anchors_preset(PRESET_TOP_WIDE)
	heading.offset_left = 16
	heading.offset_right = -16
	heading.offset_top = 68
	heading.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(heading)
	var column := VBoxContainer.new()
	heading.add_child(column)
	_kicker.theme_type_variation = &"SmallLabel"
	_name.theme_type_variation = &"TitleLabel"
	_name.add_theme_font_size_override(&"font_size", 28)
	for label: Label in [_kicker, _name]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = GROW_DIRECTION_BEGIN
	bottom.offset_left = 24
	bottom.offset_right = -24
	bottom.offset_bottom = -16
	bottom.add_theme_constant_override(&"separation", 12)
	add_child(bottom)
	var said := PanelContainer.new()
	said.theme_type_variation = &"Card"
	said.mouse_filter = MOUSE_FILTER_IGNORE
	bottom.add_child(said)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.add_child(_line)
	_explore.theme_type_variation = &"PrimaryButton"
	_explore.custom_minimum_size.y = 56
	_explore.pressed.connect(close)
	bottom.add_child(_explore)
	hide()


## Over the map of the region, where the Storyteller already stands.
func play(region_name: String, line: String) -> void:
	_kicker.text = tr("ui.region.reveal_title")
	_name.text = region_name
	_line.text = line
	_explore.text = tr("ui.region.explore")
	show()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if Motion.is_reduced():
		_fog.material = null
		_fog.modulate.a = 1.0
		_tween.tween_property(_fog, "modulate:a", 0.0, SECONDS / 2.0)
		return
	_fog.modulate.a = 1.0
	_fog.material = _material
	_material.set_shader_parameter(&"middle", size / 2.0)
	# Past the corners, dithered edge included.
	_tween.tween_method(_open_to, 0.0, size.length() / 2.0 + DITHER_WIDTH, SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func is_opening() -> bool:
	return _tween != null and _tween.is_running()


## Skips the opening.
func skip() -> void:
	if is_opening():
		_tween.custom_step(SECONDS + 1.0)
		_tween.kill()


func close() -> void:
	skip()
	hide()
	finished.emit()


func get_region_name() -> String:
	return _name.text


func get_line() -> String:
	return _line.text


func get_explore_button() -> Button:
	return _explore


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and not click.pressed:
		skip()


func _open_to(radius: float) -> void:
	_material.set_shader_parameter(&"radius", radius)
