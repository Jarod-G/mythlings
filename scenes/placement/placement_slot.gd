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
## The 48 px sprite at twice its size, as in the fight.
const SPRITE_SIZE := MonsterPortrait.LARGE
## The ghost of the monster being dragged, on the cell it hovers.
const GHOST_ALPHA := 0.45
## The bottom strip of a cell, kept for "Niv. 12": the sprite stands above it.
const LEVEL_ROW := 17.0
## Feet of a monster from the top of its portrait (`MonsterSprites.GROUND`).
const FEET := SPRITE_SIZE.y * MonsterSprites.GROUND / MonsterSprites.FRAME_SIZE
const CHIP_BACK := Color(0.08, 0.06, 0.05, 0.85)
## The ring on the ground the monster stands on.
const RING_WIDTH := 104.0
const RING_DEPTH := 26.0
const RING := Color("f2cf7a")
const RING_FOE := Color("d8636f")
const RING_LIT := Color("fff1b8")
const RING_FILL := Color(0, 0, 0, 0.25)

## An enemy: a red ring, no drag and no drop.
var foe := false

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
## The element icon and the level, on a dark chip under the ring.
var _chip := PanelContainer.new()
var _chip_row := HBoxContainer.new()


func _init(slot_row: int = -1, slot_col: int = -1, min_size: Vector2 = Vector2(48, 48)) -> void:
	row = slot_row
	col = slot_col
	custom_minimum_size = min_size
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override("font_size", 24)
	# No box: the cell is its ring on the ground.
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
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
	var back := StyleBoxFlat.new()
	back.bg_color = CHIP_BACK
	back.set_corner_radius_all(4)
	back.content_margin_left = 4.0
	back.content_margin_right = 4.0
	_chip.add_theme_stylebox_override(&"panel", back)
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_chip.offset_top = -LEVEL_ROW
	_chip.offset_bottom = 0.0
	_chip.visible = false
	add_child(_chip)
	_chip_row.add_theme_constant_override(&"separation", 3)
	_chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.add_child(_chip_row)
	_level_chip.theme_type_variation = &"SmallLabel"
	_level_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_chip.visible = false
	_chip_row.add_child(_level_chip)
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
	theme_type_variation = &"SelectedButton" if selected else &""
	queue_redraw()


func _draw() -> void:
	var centre := Vector2(size.x / 2.0, size.y - LEVEL_ROW - 3.0)
	var radius := Vector2(minf(size.x, RING_WIDTH), RING_DEPTH) / 2.0
	var points := PackedVector2Array()
	for i in 33:
		points.append(centre + Vector2(cos(TAU * i / 32.0), sin(TAU * i / 32.0)) * radius)
	var lit := theme_type_variation == &"SelectedButton"
	draw_colored_polygon(points.slice(0, 32), Color(RING_LIT, 0.35) if lit else RING_FILL)
	draw_polyline(points, RING_LIT if lit else (RING_FOE if foe else RING), 4.0 if lit else 2.0)


func get_level_text() -> String:
	return _level_chip.text if _level_chip.visible else ""


func get_badge() -> ElementBadge:
	return _badge


## What a drag from this slot carries, or null when it is empty.
func drag_data() -> Variant:
	if index < 0 or foe:
		return null
	return {"placement_index": index, "monster_id": monster_id, "element": element_id}


func _get_drag_data(_at_position: Vector2) -> Variant:
	var data: Variant = drag_data()
	if data != null:
		set_drag_preview(make_drag_preview(element_id, monster_id))
	return data


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var ok: bool = not foe and data is Dictionary and data.has("placement_index")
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
	_chip.visible = _level_chip.visible or element != ""
	if element == "":
		return
	_element = ElementBadge.make_corner_icon(element)
	_element.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chip_row.add_child(_element)
	_chip_row.move_child(_element, 0)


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
	var box := SPRITE_SIZE if picture is MonsterPortrait else BADGE_SIZE
	picture.custom_minimum_size = box
	picture.size = box
	picture.position = Vector2(-box.x / 2.0, -box.y / 2.0 - DRAG_LIFT)
	root.add_child(picture)
	return root


static func _centered_portrait() -> MonsterPortrait:
	var portrait := MonsterPortrait.new()
	portrait.size = SPRITE_SIZE
	portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	return portrait


## A portrait whose feet stay just above the level row, whatever the height of the cell.
static func _standing_portrait() -> MonsterPortrait:
	var portrait := MonsterPortrait.new()
	portrait.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	portrait.offset_left = -SPRITE_SIZE.x / 2.0
	portrait.offset_right = SPRITE_SIZE.x / 2.0
	portrait.offset_top = -LEVEL_ROW - FEET
	portrait.offset_bottom = portrait.offset_top + SPRITE_SIZE.y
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
