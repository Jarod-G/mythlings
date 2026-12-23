class_name EchoFloor
extends Button
## One floor of the tower of Les Échos perdus (#732): the stone floor with its enemies on the
## balcony and a plate. Framed in gold and warmly lit when it is the current one, dimmed above,
## marked "Franchi" below. Display only.

enum Kind {CLEARED, CURRENT, AHEAD}

const PICTURE := preload("res://assets/sprites/ambiance/tower_floor.png")
## The floor picture at 2x.
const SIZE := Vector2(360, 88)
## Where the feet stand.
const BALCONY := 70.0
const ENEMY_SIZE := Vector2(96, 96)
## Centres of the enemies stay this far from the sides.
const MARGIN := 60.0
## The tallest an enemy is drawn, so that it stays on its own floor, under the plate above.
const MAX_TALL := 66.0
## The plate ends inside its floor: the floor below is drawn over anything that sticks out.
const PLATE_HEIGHT := 23.0
const PLATE_BOTTOM := 3.0
const DIMMED := Color(0.45, 0.45, 0.55)

var _kind := Kind.AHEAD
var _plate := PanelContainer.new()
var _label := Label.new()


func _init(kind: Kind = Kind.AHEAD) -> void:
	_kind = kind
	custom_minimum_size = SIZE
	mouse_filter = MOUSE_FILTER_PASS  # a drag on a floor scrolls the tower
	focus_mode = FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	disabled = kind != Kind.CURRENT
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


## `title` is the plate's words; `enemies` is [{monster_id, element}], not shown once cleared.
func build(title: String, enemies: Array) -> void:
	var tint := DIMMED if _kind == Kind.AHEAD else Color.WHITE
	var picture := TextureRect.new()
	picture.texture = PICTURE
	picture.size = SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.self_modulate = tint
	add_child(picture)
	if _kind == Kind.CURRENT:
		add_child(_warm_light())
	if _kind != Kind.CLEARED:
		var ground := float(MonsterSprites.GROUND) / MonsterSprites.FRAME_SIZE
		var step := (SIZE.x - MARGIN * 2.0) / maxf(enemies.size() - 1, 1.0)
		for i in enemies.size():
			var id: String = enemies[i]["monster_id"]
			var portrait := MonsterPortrait.new()
			portrait.usual_colours = true
			var box := ENEMY_SIZE / maxf(MonsterDisplay.scale_of(id), 1.0)
			var texture := MonsterSprites.portrait_texture(id)
			if texture:
				var tall := texture.get_image().get_used_rect().size.y * 2.0
				box *= minf(MAX_TALL / maxf(tall, 1.0), 1.0)
			portrait.custom_minimum_size = box
			portrait.size = box
			portrait.modulate = tint
			add_child(portrait)
			portrait.show_monster(id, enemies[i]["element"], true)
			var x := SIZE.x / 2.0 if enemies.size() == 1 else MARGIN + step * i
			portrait.position = Vector2(x - box.x / 2.0,
					BALCONY - ENEMY_SIZE.y * ground + (ENEMY_SIZE.y - box.y) * ground)
	# Under the plate, so that the frame never crosses its words.
	if _kind == Kind.CURRENT:
		var frame := Panel.new()
		frame.size = SIZE
		frame.mouse_filter = MOUSE_FILTER_IGNORE
		var gold := StyleBoxFlat.new()
		gold.draw_center = false
		gold.border_color = UiPalette.GOLD
		gold.set_border_width_all(3)
		frame.add_theme_stylebox_override(&"panel", gold)
		add_child(frame)
	_build_plate(title)


func get_kind() -> Kind:
	return _kind


func get_plate() -> Control:
	return _plate


func get_plate_text() -> String:
	return _label.text


func _build_plate(title: String) -> void:
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = {Kind.CURRENT: UiPalette.PRIMARY, Kind.CLEARED: UiPalette.DEEP}.get(
			_kind, UiPalette.PANEL)
	box.border_color = UiPalette.PRIMARY_EDGE if _kind == Kind.CURRENT else UiPalette.OUTLINE
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	box.content_margin_top = 0.0
	box.content_margin_bottom = 0.0
	_plate.add_theme_stylebox_override(&"panel", box)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override(&"separation", 4)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	_plate.add_child(line)
	if _kind == Kind.CLEARED:
		var tick := Control.new()
		tick.custom_minimum_size = Vector2(14, 14)
		tick.mouse_filter = MOUSE_FILTER_IGNORE
		tick.size_flags_vertical = SIZE_SHRINK_CENTER
		tick.draw.connect(func() -> void: tick.draw_polyline(PackedVector2Array(
				[Vector2(1, 7), Vector2(5, 11), Vector2(13, 3)]), UiPalette.TEXT, 3.0))
		line.add_child(tick)
	_label.theme_type_variation = &"SmallLabel"
	_label.text = title
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	if _kind == Kind.CURRENT:  # dim text is unreadable on amber
		_label.add_theme_color_override(&"font_color", UiPalette.PRIMARY_TEXT)
		_label.add_theme_constant_override(&"outline_size", 0)
		_label.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
	line.add_child(_label)
	# Centred at its own width, whatever the theme gives the words once in the tree.
	var centre := CenterContainer.new()
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	centre.position = Vector2(0, SIZE.y - PLATE_HEIGHT - PLATE_BOTTOM)
	centre.size = Vector2(SIZE.x, PLATE_HEIGHT)
	centre.add_child(_plate)
	add_child(centre)


func _warm_light() -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(UiPalette.PRIMARY, 0.45), Color(UiPalette.PRIMARY, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var light := TextureRect.new()
	light.texture = texture
	light.size = SIZE
	light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	light.mouse_filter = MOUSE_FILTER_IGNORE
	return light
