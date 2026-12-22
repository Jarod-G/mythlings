class_name IdentityCard
extends PanelContainer
## Who a player is (#772): the avatar in its frame on the left, then a column for the name, the
## worn title and the rank. The one card of the Profile and of a player's public popup. The screen
## fills `avatar` and `column`, and adds what goes under them to `body`. Display only.

const AVATAR := Vector2(80, 80)

## Holds the avatar (a button or a picture), in its frame.
var avatar := Control.new()
var column := VBoxContainer.new()
var body := VBoxContainer.new()


func _init() -> void:
	var card := _box(UiPalette.PANEL, UiPalette.PRIMARY, 6)
	# As much room under the last line as the name takes above its text.
	card.content_margin_bottom = 12
	add_theme_stylebox_override(&"panel", card)
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", _box(UiPalette.PANEL_LIGHT, UiPalette.PRIMARY, 0))
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(frame)
	avatar.custom_minimum_size = AVATAR
	frame.add_child(avatar)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	row.add_child(column)


static func _box(fill: Color, border: Color, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	box.set_content_margin_all(margin)
	return box
