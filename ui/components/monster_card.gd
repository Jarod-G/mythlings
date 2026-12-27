class_name MonsterCard
extends Button
## The one monster card (E11-4), for every grid and list of monsters: the element backdrop, the
## sprite (a silhouette when not owned), a frame in the colour of its rarity, the element in the
## top-left corner, "Niv. n" and the awakening stars, the "!" alert and the golden outline of a
## max awakening. A screen adds its own lines under it (`add_line`, `add_row`). Display only.

## Frame colour of each rarity, none of them an element colour.
const RARITY_COLORS := {"common": Color("8b9bb4"), "rare": Color("124e89"),
		"epic": Color("68386c"), "legendary": UiPalette.GOLD}
const FRAME_BORDER := 2
## Space between the edge and the content: the text keeps clear of the frame.
const MARGIN := FRAME_BORDER + 2
const ELEMENT_SIDE := 16.0
const PORTRAIT_SIZE := Vector2(48, 48)
## The arrow of a monster that can level up, the green of Home (#917).
const GROWTH_GREEN := Color("6fd06f")

var monster_id := ""
var _backdrop := ElementBackdrop.new()
var _frame := Panel.new()
var _box := VBoxContainer.new()
var _portrait := MonsterPortrait.new()
var _element := ElementBadge.new()
var _level := HBoxContainer.new()
var _level_label := Label.new()
var _stars := TextureRect.new()
var _stars_label := Label.new()
var _outline := Panel.new()
var _badge: Badge
var _growth := PanelContainer.new()
var _growth_label := Label.new()
## E4 #736: under the element, on a monster shown in its rare colours.
var _rare := RareStar.new()


func _init() -> void:
	clip_contents = true
	# Lets a finger drag scroll the grid or list.
	mouse_filter = MOUSE_FILTER_PASS
	_backdrop.top_only = true
	add_child(_backdrop)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 0)
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, MARGIN)
	add_child(_box)
	_portrait.custom_minimum_size = PORTRAIT_SIZE
	_portrait.size_flags_horizontal = SIZE_SHRINK_CENTER
	_box.add_child(_portrait)
	_level.mouse_filter = MOUSE_FILTER_IGNORE
	_level.alignment = BoxContainer.ALIGNMENT_CENTER
	_level.add_theme_constant_override("separation", 2)
	_box.add_child(_level)
	for label: Label in [_level_label, _stars_label]:
		label.theme_type_variation = &"SmallLabel"
		_level.add_child(label)
	_stars.texture = UiIcons.texture("currency_awakening_shards")
	_stars.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_stars.mouse_filter = MOUSE_FILTER_IGNORE
	_level.add_child(_stars)
	_level.move_child(_stars, 1)
	_element.mouse_filter = MOUSE_FILTER_IGNORE
	_element.custom_minimum_size = Vector2(ELEMENT_SIDE, ELEMENT_SIDE)
	_element.position = Vector2(FRAME_BORDER + 2, FRAME_BORDER + 2)
	_element.size = _element.custom_minimum_size
	add_child(_element)
	for panel: Panel in [_frame, _outline]:
		panel.mouse_filter = MOUSE_FILTER_IGNORE
		panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(panel)
	_outline.add_theme_stylebox_override(&"panel", max_outline_style())
	_outline.hide()
	_rare.position = Vector2(FRAME_BORDER + 2, FRAME_BORDER + 2 + ELEMENT_SIDE + 2)
	_rare.hide()
	add_child(_rare)
	_build_growth()
	_badge = Badge.attach_alert(self)


## `owned` is the PlayerState monster ({level, stars}), {} when not owned: a silhouette, no level.
## `known` false (never met) keeps the card neutral: grey frame, no element.
func show_monster(id: String, element: String, rarity: String, owned: Dictionary,
		known := true) -> void:
	monster_id = id
	_portrait.show_monster(id, element, not owned.is_empty())
	_rare.visible = not owned.is_empty() and not _portrait.usual_colours \
			and MonsterSprites.shows_rare(id)
	_backdrop.element_id = element if known else ""
	_element.element_id = element
	_element.visible = known
	_frame.add_theme_stylebox_override(&"panel",
			rarity_frame(rarity if known else ""))
	_level.visible = not owned.is_empty()
	if _level.visible:
		_level_label.text = tr("ui.team.level") % owned["level"]
		var stars: int = owned["stars"]
		_stars.visible = stars > 0
		_stars_label.visible = stars > 0
		_stars_label.text = str(stars)
	_outline.visible = not owned.is_empty() and int(owned["stars"]) >= PlayerState.STARS_MAX


## A card that only shows the monster (a capture): no level, no touch.
func set_display_only() -> void:
	_level.hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE


## A small centred line under the card's content, for the screen to fill.
func add_line(text := "", color := Color(0, 0, 0, 0)) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if color.a > 0.0:
		label.add_theme_color_override("font_color", color)
	_box.add_child(label)
	return label


## Any control under the card's content.
func add_row(control: Control) -> void:
	control.mouse_filter = MOUSE_FILTER_IGNORE
	_box.add_child(control)


## The awakening stars as shown, "" for none.
func get_stars_text() -> String:
	return _stars_label.text if _level.visible and _stars_label.visible else ""


func set_alert(on: bool) -> void:
	_badge.visible = on
	_place_growth()


## The levels the monster could gain now, a green arrow in the top-right corner; 0 hides it.
func set_growth(levels: int) -> void:
	_growth.visible = levels > 0
	_growth_label.text = "+%d" % levels
	_place_growth()


func get_growth_text() -> String:
	return _growth_label.text if _growth.visible else ""


func _build_growth() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = UiPalette.OUTLINE
	back.set_corner_radius_all(6)
	back.content_margin_left = 4.0
	back.content_margin_right = 4.0
	_growth.add_theme_stylebox_override(&"panel", back)
	_growth.mouse_filter = MOUSE_FILTER_IGNORE
	_growth.set_anchors_preset(PRESET_TOP_RIGHT)
	_growth.grow_horizontal = GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_growth.add_child(row)
	var arrow := Control.new()
	arrow.custom_minimum_size = Vector2(12, 14)
	arrow.size_flags_vertical = SIZE_SHRINK_CENTER
	arrow.draw.connect(func() -> void: arrow.draw_colored_polygon(PackedVector2Array([
			Vector2(6, 0), Vector2(12, 7), Vector2(8, 7), Vector2(8, 14), Vector2(4, 14),
			Vector2(4, 7), Vector2(0, 7)]), GROWTH_GREEN))
	row.add_child(arrow)
	_growth_label.theme_type_variation = &"SmallLabel"
	row.add_child(_growth_label)
	_growth.hide()
	add_child(_growth)


## Left of the "!" when both show.
func _place_growth() -> void:
	var right := -30.0 if _badge.visible else -4.0
	_growth.offset_left = right
	_growth.offset_right = right
	_growth.offset_top = 4.0


func has_alert() -> bool:
	return _badge.visible


func has_max_outline() -> bool:
	return _outline.visible


func has_rare_star() -> bool:
	return _rare.visible


func get_portrait() -> MonsterPortrait:
	return _portrait


func get_backdrop() -> ElementBackdrop:
	return _backdrop


## What the level line of an owned monster says, in place of its level (#785).
func set_level_line(text: String) -> void:
	_level_label.text = text


func get_level_text() -> String:
	return _level_label.text if _level.visible else ""


func get_frame_color() -> Color:
	return (_frame.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color


## The frame of a rarity, grey for "" or an unknown one; transparent inside.
static func rarity_frame(rarity: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = RARITY_COLORS.get(rarity, UiPalette.MUTED)
	box.set_border_width_all(FRAME_BORDER)
	box.set_corner_radius_all(6)
	return box


## Transparent frame with a golden border, for a max-awakened monster.
static func max_outline_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = UiPalette.GLOW
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	return box
