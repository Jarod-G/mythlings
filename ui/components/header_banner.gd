class_name HeaderBanner
extends PanelContainer
## The title banner on top of a window (E10-11).

var _label := Label.new()


func _init() -> void:
	theme_type_variation = &"Banner"
	_label.theme_type_variation = &"BannerLabel"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)


func set_title(text: String) -> void:
	_label.text = text


func get_title() -> String:
	return _label.text
