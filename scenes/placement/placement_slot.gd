class_name PlacementSlot
extends Button
## One touch target of the placement screen: a grid cell (`row` / `col`) or a bench slot
## (`row` = -1, `col` = roster index). Shows the monster it holds as an element badge, starts a drag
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

var _badge: ElementBadge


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
	pressed.connect(func() -> void: tapped.emit(self))


func is_bench() -> bool:
	return row < 0


## Shows monster `monster_index` (its element badge), or nothing when it is -1.
func show_monster(monster_index: int, element: String = "") -> void:
	index = monster_index
	element_id = element
	_badge.element_id = element
	_badge.visible = monster_index >= 0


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
		set_drag_preview(make_drag_preview(element_id))
	return data


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("placement_index")


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	dropped.emit(self, int(data["placement_index"]))


## The badge that follows the finger, centered DRAG_LIFT above the touch point.
static func make_drag_preview(element: String) -> Control:
	var root := Control.new()
	var badge := ElementBadge.new()
	badge.element_id = element
	badge.custom_minimum_size = BADGE_SIZE
	badge.size = BADGE_SIZE
	badge.position = Vector2(-BADGE_SIZE.x / 2.0, -BADGE_SIZE.y / 2.0 - DRAG_LIFT)
	root.add_child(badge)
	return root
