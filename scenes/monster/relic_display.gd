class_name RelicDisplay
extends Control
## The unique relics of a monster's socket (#1031): the relic looked at on its pedestal, what it
## does and who wears it, the six of them and one button. Display only: whether it can be worn is
## asked to the core on a copy of the state.

signal equip_requested(id: String)
signal remove_requested
signal shop_requested

const WALL := Color("2c2340")
const FLOOR := Color("4a3b5c")
const BODY := Color("1c1426")
const CARD := Color("241a33")
const CARD_PICKED := Color("4b3369")
const FREE := Color("265c42")
const WORN := Color("9c3224")
const CELL_HEIGHT := 76.0
const PICTURE_SIDE := 48.0
const PULSE_SECONDS := 1.4
## The header, which the relic never covers.
const HEADER := 56.0
## The floor line, above the bottom of the stage.
const FLOOR_HEIGHT := 40.0

var _state: PlayerState
var _definition: MonsterDef
var _slot := 0
var _upgrades: Upgrades
var _uniques: UniqueRelics
var _now := 0
var _picked := ""

var _stage := Control.new()
var _back := Button.new()
var _glow := TextureRect.new()
var _pedestal := TextureRect.new()
var _relic := TextureRect.new()
var _monster := MonsterPortrait.new()
var _wearer := WearerPortrait.new(56)
var _wearer_text := Label.new()
var _name := Label.new()
var _effect := Label.new()
var _status := Label.new()
var _note := Label.new()
var _button := Button.new()
var _cells := {}  # id -> {button, picture, name, wearer}
var _grid := GridContainer.new()
var _pulse: Tween


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = BODY
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	_build_stage(column)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	column.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	margin.add_child(body)
	_build_parchment(body)
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(_grid)
	_button.theme_type_variation = &"PrimaryButton"
	_button.custom_minimum_size = Vector2(0, 52)
	_button.pressed.connect(_act)
	body.add_child(_button)
	hide()


## Call once.
func setup(upgrades: Upgrades, uniques: UniqueRelics) -> void:
	_upgrades = upgrades
	_uniques = uniques
	for item in uniques.items():
		_grid.add_child(_build_cell(item["id"]))


## Opens on the first free relic, else on the first worn one.
func open(state: PlayerState, definition: MonsterDef, slot: int, now: int) -> void:
	_state = state
	_definition = definition
	_slot = slot
	_now = now
	_monster.show_monster(definition.id, definition.element, true)
	var owned := _state.get_uniques()
	var free := owned.filter(func(id: String) -> bool: return WearerPortrait.wearer_of(_state, id) == "")
	_picked = ""
	if not free.is_empty():
		_picked = free[0]
	elif not owned.is_empty():
		_picked = owned[0]
	show()
	_refresh()


## A tap on a relic: looks at it, or goes to the shop for one not owned.
func pick(id: String) -> void:
	if not id in _state.get_uniques():
		shop_requested.emit()
		return
	_picked = id
	_refresh()


func get_picked() -> String:
	return _picked


func get_action_button() -> Button:
	return _button


func get_back_button() -> Button:
	return _back


func get_cell(id: String) -> Button:
	return _cells[id]["button"]


func get_cell_wearer(id: String) -> WearerPortrait:
	return _cells[id]["wearer"]


## What the parchment says, one a line.
func get_text() -> String:
	var lines := PackedStringArray([_name.text, _effect.text, _status.text])
	if _note.visible:
		lines.append(_note.text)
	return "\n".join(lines)


func _build_stage(column: VBoxContainer) -> void:
	_stage.size_flags_vertical = SIZE_EXPAND_FILL
	_stage.custom_minimum_size.y = 150.0
	_stage.clip_contents = true
	_stage.draw.connect(_draw_stage)
	_stage.resized.connect(_place)
	column.add_child(_stage)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.55))
	gradient.set_color(1, Color(1, 1, 1, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_glow.texture = texture
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_pedestal.texture = load("res://assets/sprites/relics/pedestal.png")
	for picture: TextureRect in [_glow, _pedestal, _relic]:
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		_stage.add_child(picture)
	_monster.size = Vector2(72, 72)
	_monster.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.add_child(_monster)
	_stage.add_child(_wearer)
	_wearer_text.text = "ui.relics.wears"
	_wearer_text.theme_type_variation = &"SmallLabel"
	_wearer_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(_wearer_text)
	var header := VBoxContainer.new()
	header.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE,
			int(ScreenTemplate.MARGIN))
	_stage.add_child(header)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.unique_relics.name"
	title.add_theme_font_size_override("font_size", 20)
	header.add_child(title)
	_back.text = "ui.monster.back"
	_back.pressed.connect(hide)
	header.add_child(_back)
	ScreenTemplate.add_header(header, title, _back)


func _build_parchment(body: VBoxContainer) -> void:
	var parchment := PanelContainer.new()
	parchment.theme_type_variation = &"Parchment"
	body.add_child(parchment)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	parchment.add_child(lines)
	for label: Label in [_name, _effect, _status, _note]:
		label.theme_type_variation = &"ParchmentLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 13)
		lines.add_child(label)
	_name.add_theme_font_size_override("font_size", 20)


func _build_cell(id: String) -> Button:
	var button := Button.new()
	button.name = id
	button.custom_minimum_size = Vector2(0, CELL_HEIGHT)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(pick.bind(id))
	var content := VBoxContainer.new()
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 2)
	content.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(content)
	var picture := TextureRect.new()
	picture.texture = load(UniqueShopScreen.ICON % id)
	picture.custom_minimum_size = Vector2(PICTURE_SIDE, PICTURE_SIDE)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(picture)
	var label := Label.new()
	label.theme_type_variation = &"SmallLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 12)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(label)
	var wearer := WearerPortrait.new()
	wearer.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_KEEP_SIZE, 2)
	button.add_child(wearer)
	_cells[id] = {"button": button, "picture": picture, "name": label, "wearer": wearer}
	return button


func _refresh() -> void:
	var owned := _state.get_uniques()
	for id: String in _cells:
		var cell: Dictionary = _cells[id]
		var has: bool = id in owned
		cell["picture"].modulate = Color.WHITE if has else Color(0, 0, 0, 0.55)
		cell["name"].text = tr("relic.%s.name" % id) if has else tr("ui.relics.market")
		cell["wearer"].show_monster(WearerPortrait.wearer_of(_state, id) if has else "")
		var box := StyleBoxFlat.new()
		box.bg_color = CARD_PICKED if id == _picked else CARD
		box.border_color = UiPalette.GOLD if id == _picked else CARD_PICKED
		box.set_border_width_all(2)
		box.set_corner_radius_all(6)
		for style: String in ["normal", "hover", "pressed", "focus"]:
			cell["button"].add_theme_stylebox_override(style, box)
	_show_picked()
	_place()


func _show_picked() -> void:
	var has := _picked != ""
	_button.visible = has
	_relic.visible = has
	_glow.visible = has
	_wearer_text.visible = false
	_wearer.show_monster("")
	if not has:
		return
	_relic.texture = load(UniqueShopScreen.ICON % _picked)
	for item in _uniques.items():
		if item["id"] == _picked:
			_glow.modulate = UiPalette.element(item["element"])
	_name.text = tr("relic.%s.name" % _picked)
	_effect.text = tr("relic.%s.desc" % _picked)
	var wearer := WearerPortrait.wearer_of(_state, _picked)
	_status.text = tr("ui.relics.free") if wearer == "" \
			else tr("ui.relics.worn") % tr("monster.%s.name" % wearer)
	_status.add_theme_color_override("font_color", FREE if wearer == "" else WORN)
	if wearer != "" and wearer != _definition.id:
		_wearer.show_monster(wearer)
		_wearer_text.visible = true
	var relic: Variant = _state.get_monster(_definition.id)["relics"][_slot]
	var worn_here: bool = relic != null and relic.get("unique") == _picked
	var trial := PlayerState.from_dict(_state.to_dict())
	var refused := not worn_here \
			and not trial.equip_unique(_definition.id, _slot, _picked, _upgrades, _now).is_empty()
	var refund := trial.get_currency("gold") - _state.get_currency("gold")
	_note.visible = refused or refund > 0
	if refused:
		_note.text = tr("ui.monster.unique_one")
	elif refund > 0:
		_note.text = tr("ui.monster.unique_refund") % NumberFormat.compact(refund)
	_button.disabled = refused
	if worn_here:
		_button.text = tr("ui.monster.unique_remove")
	elif wearer != "" and wearer != _definition.id:
		_button.text = tr("ui.relics.take") % _short_name(wearer)
	else:
		_button.text = tr("ui.relics.equip")


## "Renard" of "Renard de Braise": the button holds one line.
func _short_name(monster_id: String) -> String:
	var full := tr("monster.%s.name" % monster_id)
	var first := full.get_slice(" ", 0)
	return first if first.length() > 3 else full


func _act() -> void:
	var relic: Variant = _state.get_monster(_definition.id)["relics"][_slot]
	if relic != null and relic.get("unique") == _picked:
		remove_requested.emit()
	else:
		equip_requested.emit(_picked)


func _place() -> void:
	var at := _stage.size
	var floor_y := at.y - FLOOR_HEIGHT
	# Whole sprite pixels: the pedestal and the relic are 48 px.
	var zoom := clampf(floorf((at.y - HEADER) / (48.0 * 1.6) * 2.0) / 2.0, 1.0, 3.0)
	var side := 48.0 * zoom
	_pedestal.size = Vector2(side, side)
	_pedestal.position = Vector2(roundf((at.x - side) / 2.0), at.y - side - 8.0)
	_relic.size = Vector2(side, side)
	_relic.position = Vector2(_pedestal.position.x, _pedestal.position.y - side * 0.6)
	_glow.size = Vector2(side, side) * 2.0
	_glow.position = _relic.position - Vector2(side, side) / 2.0
	_monster.position = Vector2(16.0, floor_y - _monster.size.y + 8.0)
	_wearer.position = Vector2(at.x - _wearer.size.x - 24.0, floor_y - _wearer.size.y - 8.0)
	_wearer_text.size = Vector2(80, 16)
	_wearer_text.position = Vector2(_wearer.position.x - 12.0, floor_y + 4.0)
	_stage.queue_redraw()
	_start_pulse()


## The glow breathes; still with reduced motion.
func _start_pulse() -> void:
	if _pulse:
		_pulse.kill()
		_pulse = null
	_glow.self_modulate.a = 1.0
	if Motion.is_reduced() or not is_inside_tree() or not _glow.visible:
		return
	_pulse = _glow.create_tween().set_loops()
	_pulse.tween_property(_glow, "self_modulate:a", 0.5, PULSE_SECONDS)
	_pulse.tween_property(_glow, "self_modulate:a", 1.0, PULSE_SECONDS)


func _draw_stage() -> void:
	var at := _stage.size
	var floor_y := at.y - FLOOR_HEIGHT
	_stage.draw_rect(Rect2(Vector2.ZERO, at), WALL)
	_stage.draw_rect(Rect2(0, floor_y, at.x, FLOOR_HEIGHT), FLOOR)
	_stage.draw_rect(Rect2(0, floor_y, at.x, 3.0), UiPalette.GOLD)
