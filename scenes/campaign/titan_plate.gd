class_name TitanPlate
extends PanelContainer
## « Niveau max +5 » beside a region Titan worth beating (#899). Display only.

const ARROW := Color("6fd06f")

var _label := Label.new()


func _init() -> void:
	theme_type_variation = &"Card"
	mouse_filter = MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	var arrow := Control.new()
	arrow.custom_minimum_size = Vector2(12, 16)
	arrow.size_flags_vertical = SIZE_SHRINK_CENTER
	arrow.mouse_filter = MOUSE_FILTER_IGNORE
	arrow.draw.connect(func() -> void: arrow.draw_colored_polygon(PackedVector2Array([
			Vector2(6, 0), Vector2(12, 7), Vector2(8, 7), Vector2(8, 16), Vector2(4, 16),
			Vector2(4, 7), Vector2(0, 7)]), ARROW))
	row.add_child(arrow)
	_label.theme_type_variation = &"SmallLabel"
	row.add_child(_label)


## Shows the gain of `step` levels; 0 hides the plate.
func show_step(step: int) -> void:
	visible = step > 0
	_label.text = tr("ui.titan_map.plate") % step


func get_text() -> String:
	return _label.text if visible else ""
