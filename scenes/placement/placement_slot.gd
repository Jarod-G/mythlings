class_name PlacementSlot
extends Button
## One touch target of the placement screen: a grid cell (`row` / `col`) or a bench slot
## (`row` = -1, `col` = roster index). Shows the monster it holds (its sprite with the element icon,
## or its element badge), starts a drag
## from it and accepts drops. Display only: PlacementScreen decides what a tap or a drop does.

signal tapped(slot: PlacementSlot)
signal dropped(slot: PlacementSlot, index: int)
## A ghost appeared here: the others hide theirs.
signal ghost_shown(slot: PlacementSlot)

## The drag preview is drawn this far above the touch point, so the finger does not hide it.
const DRAG_LIFT := 56.0
const BADGE_SIZE := Vector2(64, 64)
## The ghost of the monster being dragged, on the cell it hovers.
const GHOST_ALPHA := 0.45
## The bottom strip of a cell, kept for "Niv. 12": the sprite stands above it.
const LEVEL_ROW := 17.0
## Feet of a monster from the top of its portrait (`MonsterSprites.GROUND`).
const FEET := BADGE_SIZE.y * MonsterSprites.GROUND / MonsterSprites.FRAME_SIZE
## Where the element icon sits, in the top-left corner of the cell.
const ELEMENT_AT := Vector2(4, 4)

var row := -1
var col := -1
## Roster index of the monster shown here, or -1.
var index := -1
var element_id := ""
var monster_id := ""

var _badge: ElementBadge
var _portrait: MonsterPortrait
var _ghost: MonsterPortrait
## "Niv. 12" under the monster.
var _level_chip := Label.new()
var _element: TextureRect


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
	_portrait = _standing_portrait()
	_portrait.visible = false
	add_child(_portrait)
	_ghost = _standing_portrait()
	_ghost.visible = false
	_ghost.modulate.a = GHOST_ALPHA
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ghost)
	_level_chip.theme_type_variation = &"SmallLabel"
	_level_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_chip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_level_chip.offset_top = -LEVEL_ROW
	_level_chip.offset_bottom = -1.0
	_level_chip.offset_right = -6.0
	_level_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level_chip.visible = false
	add_child(_level_chip)
	pressed.connect(func() -> void: tapped.emit(self))


func is_bench() -> bool:
	return row < 0


## Shows monster `monster_index` (its sprite, else its element badge), or nothing when it is -1.
func show_monster(monster_index: int, element: String = "", id: String = "", level := 0) -> void:
	index = monster_index
	_level_chip.visible = monster_index >= 0 and level > 0
	_level_chip.text = tr("ui.placement.level") % level if level > 0 else ""
	element_id = element
	monster_id = id
	_badge.element_id = element
	var with_sprite := monster_index >= 0 and _show_sprite(_portrait, id, element, false)
	_portrait.visible = with_sprite
	_show_element(element if with_sprite else "")
	_badge.visible = monster_index >= 0 and not with_sprite
	# An empty cell of the grid invites a tap: "+" opens the sheet of monsters to put there.
	text = "+" if monster_index < 0 and row >= 0 else ""


func set_selected(selected: bool) -> void:
	theme_type_variation = &"PrimaryButton" if selected else &""


func get_level_text() -> String:
	return _level_chip.text if _level_chip.visible else ""


func get_badge() -> ElementBadge:
	return _badge


## What a drag from this slot carries, or null when it is empty.
func drag_data() -> Variant:
	if index < 0:
		return null
	return {"placement_index": index, "monster_id": monster_id, "element": element_id}


func _get_drag_data(_at_position: Vector2) -> Variant:
	var data: Variant = drag_data()
	if data != null:
		set_drag_preview(make_drag_preview(element_id, monster_id))
	return data


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and data.has("placement_index")
	if ok:
		_show_ghost(data.get("monster_id", ""), data.get("element", ""))
	return ok


## Hovering a cell with a monster in hand shows where it would stand.
func _show_ghost(id: String, element: String) -> void:
	if _ghost.visible or id == "" or not _show_sprite(_ghost, id, element, false):
		return
	_ghost.visible = true
	ghost_shown.emit(self)


func has_ghost() -> bool:
	return _ghost.visible


func hide_ghost() -> void:
	_ghost.visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_DRAG_END:
		hide_ghost()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	hide_ghost()
	dropped.emit(self, int(data["placement_index"]))


func _show_element(element: String) -> void:
	if _element:
		_element.free()
		_element = null
	if element == "":
		return
	_element = ElementBadge.make_corner_icon(element)
	add_child(_element)
	_element.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_element.position = ELEMENT_AT


## The element icon of the cell, null when it shows no sprite.
func get_element_icon() -> TextureRect:
	return _element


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


## A portrait whose feet stay just above the level row, whatever the height of the cell.
static func _standing_portrait() -> MonsterPortrait:
	var portrait := MonsterPortrait.new()
	portrait.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	portrait.offset_left = -BADGE_SIZE.x / 2.0
	portrait.offset_right = BADGE_SIZE.x / 2.0
	portrait.offset_top = -LEVEL_ROW - FEET
	portrait.offset_bottom = portrait.offset_top + BADGE_SIZE.y
	return portrait


## Draws monster `id` in `portrait`, with its element icon in the top-left corner unless `corner`
## is false. False when it has no sprite.
static func _show_sprite(portrait: MonsterPortrait, id: String, element: String,
		corner := true) -> bool:
	if id == "" or MonsterSprites.frames_for(id) == null:
		return false
	portrait.show_monster(id, element, true)
	if portrait.has_meta(&"icon"):
		portrait.get_meta(&"icon").free()
		portrait.remove_meta(&"icon")
	if corner:
		var icon := ElementBadge.make_corner_icon(element)
		portrait.add_child(icon)
		icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
		icon.position = Vector2.ZERO
		portrait.set_meta(&"icon", icon)
	return true
