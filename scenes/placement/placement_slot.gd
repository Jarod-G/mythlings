class_name PlacementSlot
extends Button
## One touch target of the placement screen: a grid cell (`row` / `col`) or a bench slot
## (`row` = -1, `col` = roster index). Shows the monster it holds (its sprite with the element icon,
## or its element badge), starts a drag
## from it and accepts drops. Display only: PlacementScreen decides what a tap or a drop does.

signal tapped(slot: PlacementSlot)
signal dropped(slot: PlacementSlot, index: int)

## The drag preview is drawn this far above the touch point, so the finger does not hide it.
const DRAG_LIFT := 56.0
const BADGE_SIZE := Vector2(48, 48)

var row := -1
var col := -1
## Roster index of the monster shown here, or -1.
var index := -1
var element_id := ""
var monster_id := ""

var _badge: ElementBadge
var _portrait: MonsterPortrait


func _init(slot_row: int = -1, slot_col: int = -1, min_size: Vector2 = Vector2(48, 48)) -> void:
	row = slot_row
	col = slot_col
	custom_minimum_size = min_size
	focus_mode = Control.FOCUS_NONE
	_badge = ElementBadge.new()
	_badge.custom_minimum_size = BADGE_SIZE
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.size = BADGE_SIZE
	_badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_badge.visible = false
	add_child(_badge)
	_portrait = _centered_portrait()
	_portrait.visible = false
	add_child(_portrait)
	pressed.connect(func() -> void: tapped.emit(self))


func is_bench() -> bool:
	return row < 0


## Shows monster `monster_index` (its sprite, else its element badge), or nothing when it is -1.
func show_monster(monster_index: int, element: String = "", id: String = "") -> void:
	index = monster_index
	element_id = element
	monster_id = id
	_badge.element_id = element
	var with_sprite := monster_index >= 0 and _show_sprite(_portrait, id, element)
	_portrait.visible = with_sprite
	_badge.visible = monster_index >= 0 and not with_sprite
	# An empty cell of the grid invites a tap: "+" opens the sheet of monsters to put there.
	text = "+" if monster_index < 0 and row >= 0 else ""


func set_selected(selected: bool) -> void:
	theme_type_variation = &"PrimaryButton" if selected else &""


func get_badge() -> ElementBadge:
	return _badge


## What a drag from this slot carries, or null when it is empty.
func drag_data() -> Variant:
	if index < 0:
		return null
	return {"placement_index": index}


func _get_drag_data(_at_position: Vector2) -> Variant:
	var data: Variant = drag_data()
	if data != null:
		set_drag_preview(make_drag_preview(element_id, monster_id))
	return data


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("placement_index")


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	dropped.emit(self, int(data["placement_index"]))


## The sprite shown instead of the badge, hidden when there is none.
func get_portrait() -> MonsterPortrait:
	return _portrait


## The monster that follows the finger, centered DRAG_LIFT above the touch point.
static func make_drag_preview(element: String, id: String = "") -> Control:
	var root := Control.new()
	var picture: Control = _centered_portrait()
	if not _show_sprite(picture, id, element):
		picture.free()
		var badge := ElementBadge.new()
		badge.element_id = element
		picture = badge
	picture.set_anchors_preset(Control.PRESET_TOP_LEFT)
	picture.custom_minimum_size = BADGE_SIZE
	picture.size = BADGE_SIZE
	picture.position = Vector2(-BADGE_SIZE.x / 2.0, -BADGE_SIZE.y / 2.0 - DRAG_LIFT)
	root.add_child(picture)
	return root


static func _centered_portrait() -> MonsterPortrait:
	var portrait := MonsterPortrait.new()
	portrait.size = BADGE_SIZE
	portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	return portrait


## Draws monster `id` in `portrait` with its element icon. False when it has no sprite.
static func _show_sprite(portrait: MonsterPortrait, id: String, element: String) -> bool:
	if id == "" or MonsterSprites.frames_for(id) == null:
		return false
	portrait.show_monster(id, element, true)
	if portrait.has_meta(&"icon"):
		portrait.get_meta(&"icon").free()
	var corner := ElementBadge.make_corner_icon(element)
	portrait.add_child(corner)
	portrait.set_meta(&"icon", corner)
	return true
