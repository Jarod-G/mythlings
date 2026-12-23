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
	theme_type_variation = &"TightCard"
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"Plate"
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(frame)
	avatar.custom_minimum_size = AVATAR
	frame.add_child(avatar)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	row.add_child(column)
