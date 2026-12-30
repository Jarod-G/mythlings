class_name TalentTree
extends Control
## The tree of the talent screen (#1011): the monster on top, the three tiers as three rows of three
## round nodes, and a golden line from the monster through the chosen ones. Display only.

signal picked(talent_id: String)

const PICTURE := "res://assets/sprites/ambiance/el_%s.png"
const NODE := Vector2(48.0, 64.0)
const CAPTION := 13.0
const NAMES := 32.0
## Below the header: the rows never climb over the monster.
const TOP := 50.0
const MONSTER := 36.0
const LINK_WIDTH := 4.0
const GROW_SECONDS := 0.3

var _picture: Texture2D
var _islet := ElementIslet.new()
var _captions: Array[Label] = []
var _nodes: Array[Button] = []
var _names: Array[VBoxContainer] = []
var _badges: Array[Badge] = []
## As given to `show_tiers`, one {level, locked, nodes: [{id, name, value, icon, state, badge}]}.
var _tiers: Array = []
var _selected := ""
## The tier whose line is growing, and how far (0 to 1).
var _growing := -1
var _grown := 1.0


func _init() -> void:
	clip_contents = true
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size.y = TOP + MONSTER + PlayerState.TALENT_TIERS * (CAPTION + NODE.x + NAMES)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_islet.size = ElementIslet.SIZE
	add_child(_islet)
	var group := ButtonGroup.new()
	for i in PlayerState.TALENT_TIERS:
		var caption := _outlined(&"SmallLabel")
		add_child(caption)
		_captions.append(caption)
		for j in 3:
			var node := Button.new()
			node.toggle_mode = true
			node.button_group = group
			node.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			node.expand_icon = true
			node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var index := _nodes.size()
			node.pressed.connect(func() -> void: picked.emit(_info(index)["id"]))
			node.draw.connect(_draw_node.bind(index))
			add_child(node)
			_nodes.append(node)
			# On the rim, not over the picture.
			var badge := Badge.attach_alert(node)
			badge.offset_left = -16.0
			badge.offset_right = 8.0
			badge.offset_top = -4.0
			_badges.append(badge)
			var lines := VBoxContainer.new()
			lines.add_theme_constant_override("separation", -3)
			lines.mouse_filter = MOUSE_FILTER_IGNORE
			for k in 2:
				lines.add_child(_outlined(&"SmallLabel"))
			(lines.get_child(1) as Label).add_theme_color_override("font_color", RelicPanel.GAIN)
			add_child(lines)
			_names.append(lines)
	resized.connect(_place)


func show_monster(monster_id: String, element: String) -> void:
	_picture = load(PICTURE % element)
	_islet.element_id = element
	_islet.show_monster(monster_id, element, true)


func show_tiers(tiers: Array, selected: String) -> void:
	_tiers = tiers
	_selected = selected
	for i in _tiers.size():
		var locked: bool = _tiers[i]["locked"]
		_captions[i].text = tr("ui.monster.talent_tier") % _tiers[i]["level"]
		_captions[i].modulate = Color(1, 1, 1, 0.6) if locked else Color.WHITE
		for j in 3:
			var index := i * 3 + j
			var info := _info(index)
			var node := _nodes[index]
			var state: String = info["state"]
			node.icon = info["icon"]
			node.tooltip_text = info["name"]
			node.set_pressed_no_signal(info["id"] == selected)
			for box: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				node.add_theme_stylebox_override(box, _ring(state, info["id"] == selected))
			for color: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
					"icon_hover_pressed_color", "icon_focus_color"]:
				node.add_theme_color_override(color, _tint(state))
			(_names[index].get_child(0) as Label).text = info["name"]
			var value := _names[index].get_child(1) as Label
			value.text = info["value"]
			value.visible = info["value"] != ""
			_names[index].modulate = Color(1, 1, 1, 0.6) if state in ["dim", "locked"] \
					else Color.WHITE
			_badges[index].visible = info["badge"]
			node.queue_redraw()
	_place()


## The line of `tier` (from 1) grows to its node, which lights up; still with reduced motion.
func grow(tier: int) -> void:
	if Motion.is_reduced():
		return
	_growing = tier - 1
	_set_grown(0.0)
	var tween := create_tween()
	tween.tween_method(_set_grown, 0.0, 1.0, GROW_SECONDS)
	tween.tween_callback(func() -> void:
		for i in 3:
			var index := _growing * 3 + i
			if _info(index)["state"] == "chosen":
				Motion.sparkle(_nodes[index])
		_growing = -1)


func get_node_button(talent_id: String) -> Button:
	for i in _nodes.size():
		if _info(i)["id"] == talent_id:
			return _nodes[i]
	return null


func get_state(talent_id: String) -> String:
	return _info(_nodes.find(get_node_button(talent_id)))["state"]


func has_badge(talent_id: String) -> bool:
	return _badges[_nodes.find(get_node_button(talent_id))].visible


func _info(index: int) -> Dictionary:
	return _tiers[floori(index / 3.0)]["nodes"][index % 3]


func _set_grown(value: float) -> void:
	_grown = value
	queue_redraw()


func _node_side() -> float:
	var rows := float(PlayerState.TALENT_TIERS)
	return clampf((size.y - TOP - MONSTER) / rows - CAPTION - NAMES, NODE.x, NODE.y)


func _row_height() -> float:
	return CAPTION + _node_side() + NAMES


## Top of the first row: the rows rest on the bottom of the tree.
func _rows_top() -> float:
	return size.y - PlayerState.TALENT_TIERS * _row_height()


func _center(index: int) -> Vector2:
	return Vector2(size.x * (index % 3 * 2 + 1) / 6.0,
			_rows_top() + floori(index / 3.0) * _row_height() + CAPTION + _node_side() / 2.0)


## Where the golden line starts, under the monster's feet.
func _heart() -> Vector2:
	return Vector2(size.x / 2.0, _rows_top())


func _place() -> void:
	var side := _node_side()
	# The monster stands between the title and the first row, whole sprite pixels.
	var zoom := 1.5 if _rows_top() - TOP >= 90.0 else 1.0
	_islet.scale = Vector2.ONE * zoom
	_islet.position = Vector2(roundf((size.x - ElementIslet.SIZE.x * zoom) / 2.0),
			roundf(_rows_top() - ElementIslet.FEET * zoom))
	_islet.fit_height((_rows_top() - TOP) / zoom - ElementIslet.FLOAT_PIXELS)
	for i in _captions.size():
		_captions[i].position = Vector2(8.0, _rows_top() + i * _row_height() - 2.0)
	for i in _nodes.size():
		_nodes[i].size = Vector2(side, side)
		_nodes[i].position = (_center(i) - _nodes[i].size / 2.0).round()
		var width := size.x / 3.0
		_names[i].position = Vector2(roundf(_center(i).x - width / 2.0), _center(i).y + side / 2.0)
		_names[i].size = Vector2(width, NAMES)
	queue_redraw()


func _draw() -> void:
	var seam := _rows_top() + CAPTION
	if _picture:
		var zoom := maxf(AmbiancePicture.SCALE, ceilf(seam / _picture.get_height()))
		var at := Vector2(roundf((size.x - _picture.get_width() * zoom) / 2.0), 0.0)
		AmbiancePicture.cover(self, _picture, at, Vector2(size.x, seam), zoom)
	var clear := Color(UiPalette.BACKGROUND, 0.0)
	draw_polygon([Vector2(0, seam - 56), Vector2(size.x, seam - 56), Vector2(size.x, seam),
			Vector2(0, seam)], [clear, clear, UiPalette.BACKGROUND, UiPalette.BACKGROUND])
	if _tiers.is_empty():
		return
	var lock := UiIcons.texture("lock", 24)
	for i in _tiers.size():
		if _tiers[i]["locked"]:
			draw_texture_rect(lock, Rect2(8.0, _captions[i].position.y + 1.0, 16, 16), false)
			_captions[i].position.x = 26.0
	var from := _heart()
	for i in _tiers.size():
		var chosen := -1
		for j in 3:
			if _info(i * 3 + j)["state"] == "chosen":
				chosen = i * 3 + j
		if chosen >= 0:
			var to := _center(chosen)
			if i == _growing:
				to = from.lerp(to, _grown)
			draw_line(from, to, UiPalette.PRIMARY, LINK_WIDTH)
			from = _center(chosen)
		elif not _tiers[i]["locked"]:
			# The first open tier: the three ways the line can take.
			for j in 3:
				draw_line(from, _center(i * 3 + j), UiPalette.PANEL_LIGHT, LINK_WIDTH)
			return


## The dashed rim of the node the parchment shows, when it is not the chosen one.
func _draw_node(index: int) -> void:
	if _tiers.is_empty() or _info(index)["id"] != _selected or _info(index)["state"] == "chosen":
		return
	var node := _nodes[index]
	for i in 12:
		var from := TAU * i / 12.0
		node.draw_arc(node.size / 2.0, node.size.x / 2.0 - 2.0, from, from + TAU / 20.0, 4,
				UiPalette.GOLD, 3.0)


static func _tint(state: String) -> Color:
	match state:
		"locked":
			return Color(0.45, 0.45, 0.45)
		"dim":
			return Color(1, 1, 1, 0.45)
	return Color.WHITE


static func _ring(state: String, selected: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PANEL if state in ["chosen", "open"] else UiPalette.BACKGROUND
	box.set_corner_radius_all(int(NODE.y / 2.0))
	box.set_border_width_all(4)
	box.border_color = UiPalette.GOLD if state == "chosen" \
			else UiPalette.MUTED if state == "open" else UiPalette.OUTLINE
	if selected and state != "chosen":
		box.border_color = Color.TRANSPARENT
	box.set_content_margin_all(12)
	if state == "chosen" or selected:
		box.shadow_color = Color(UiPalette.GOLD, 0.55)
		box.shadow_size = 8 if state == "chosen" else 4
	return box


static func _outlined(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", UiPalette.OUTLINE)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label
