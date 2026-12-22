class_name Badge
extends PanelContainer
## A small marker over a card or tab (E10-1): a lock, "new" or a count.

var _icon := TextureRect.new()
var _label := Label.new()


func _init() -> void:
	theme_type_variation = &"Badge"
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := HBoxContainer.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_label.theme_type_variation = &"BadgeLabel"
	box.add_child(_icon)
	box.add_child(_label)
	add_child(box)


## A hidden "!" in the top-right corner of `host` (a button, a tab, a card): the same look and place
## everywhere (E10-62). The owner shows it when what is behind it can be done.
static func attach_alert(host: Control) -> Badge:
	var badge := Badge.new()
	badge.show_alert()
	badge.hide()
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -28.0
	badge.offset_right = -4.0
	badge.offset_top = 4.0
	host.add_child(badge)
	return badge


## The round red "!" of something waiting.
func show_alert() -> void:
	_show(null, "!")
	theme_type_variation = &"AlertBadge"
	custom_minimum_size = Vector2(24, 24)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## A small red dot with no text (nav tabs).
func show_dot() -> void:
	show_alert()
	_label.text = ""
	_label.hide()
	custom_minimum_size = Vector2(12, 12)


func show_lock() -> void:
	_show(UiIcons.texture("lock"), "")


func show_new() -> void:
	_show(null, tr("ui.badge.new"))


## Hidden for a count of 0 or less.
func show_count(count: int) -> void:
	_show(null, NumberFormat.compact(count))
	visible = count > 0


func get_text() -> String:
	return _label.text


func has_icon() -> bool:
	return _icon.visible


func _show(icon: Texture2D, text: String) -> void:
	theme_type_variation = &"Badge"
	custom_minimum_size = Vector2.ZERO
	_icon.texture = icon
	_icon.visible = icon != null
	_label.text = text
	_label.visible = text != ""
	show()
