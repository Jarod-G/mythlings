class_name StorytellerScreen
extends Control
## The Conteur tab (E16-9): the Storyteller in the middle, the 5 gear slots around them, the team
## effects under them; a tap on a slot opens the items that fit it, compared with the worn one.
## Display only: every rule is StorytellerGear's.

## The Atelier sends the player to farm `currency`.
signal source_requested(currency: String)

const SHEET_HEIGHT := 320.0
## The least room of the island: it overflows it a little (#946).
const STAGE_MIN_HEIGHT := 150.0
## The room of the "Vos effets" list, which scrolls past it: the least, and the most a tall screen
## gives it.
const EFFECTS_HEIGHT := 120.0
const EFFECTS_TALL := 190.0
## The height of this screen on a 360x640 phone, above the navigation bar.
const SHORT_HEIGHT := 560.0
## The night sky of the island, at the island's scale.
const SKY := preload("res://assets/sprites/ambiance/sky.png")
const SKY_SCALE := 3.0
## Where the sky starts, from the top of the island's stage.
const SKY_TOP := -150.0
## How far the sky reaches behind the slots, and the height over which it fades into the background.
const SKY_UNDER_SLOTS := 40.0
const SKY_FADE := 72.0
const RARITY_COLORS := {
	"common": UiPalette.TEXT_DIM,
	"rare": UiPalette.SECONDARY,
	"epic": UiPalette.ELEMENTS["mist"],
	"legendary": UiPalette.PRIMARY,
	"mythic": UiPalette.DANGER,
}

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _state: PlayerState
var _rules: StorytellerGear
var _shown := false
var _tiles := {}  # slot -> GearTile
var _stage := StorytellerIslet.new()
var _effects := VBoxContainer.new()
var _loader: DataLoader
var _sheet := ColorRect.new()
var _sheet_title := Label.new()
var _sheet_list := VBoxContainer.new()
var _sky := Control.new()
var _slots: Control
var _appearance_button := Button.new()
var _atelier_button := Button.new()
var _atelier_alert: Badge
var _atelier: AtelierScreen


func setup(loader: DataLoader) -> void:
	_loader = loader
	_rules = StorytellerGear.load_from(loader)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = UiPalette.BACKGROUND
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)
	_sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sky.mouse_filter = MOUSE_FILTER_IGNORE
	_sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(ScreenTemplate.MARGIN))
	column.add_theme_constant_override(&"separation", 4)
	add_child(column)
	var title := Label.new()
	title.text = tr("ui.conteur.title")
	title.theme_type_variation = &"TitleLabel"
	ScreenTemplate.add_header(column, title)
	column.add_child(_build_stage())
	_slots = _build_slots()
	_slots.item_rect_changed.connect(_sky.queue_redraw)
	column.add_child(_slots)
	column.add_child(_build_bonus_block())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 8)
	column.add_child(actions)
	for pair: Array in [[_appearance_button, "ui.conteur.appearance"], [_atelier_button, "ui.atelier.title"]]:
		var button: Button = pair[0]
		button.text = tr(pair[1])
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(button)
	_appearance_button.pressed.connect(open_appearance)
	_atelier_button.pressed.connect(open_atelier)
	_atelier_button.theme_type_variation = &"PrimaryButton"
	_atelier_alert = Badge.attach_alert(_atelier_button)
	actions.add_child(_build_info())
	_build_sheet()


func show_state(state: PlayerState) -> void:
	_state = state
	_sheet.hide()
	if _atelier:
		_atelier.hide()
	_refresh()


func get_slot_button(slot: String) -> Button:
	return _tiles[slot].button


func get_slot_tile(slot: String) -> GearTile:
	return _tiles[slot]


func get_stage() -> StorytellerIslet:
	return _stage


## The lines of "Vos effets": the sentence of each worn item, then the main stats; a single note
## when nothing is worn.
func get_effect_lines() -> Array[Control]:
	var lines: Array[Control] = []
	for child in _effects.get_children():
		lines.append(child)
	return lines


func get_appearance_button() -> Button:
	return _appearance_button


func get_atelier_button() -> Button:
	return _atelier_button


func get_atelier() -> AtelierScreen:
	return _atelier


func open_atelier() -> void:
	if _atelier == null:
		_atelier = AtelierScreen.new()
		add_child(_atelier)
		_atelier.setup(_loader)
		_atelier.clock = clock
		_atelier.closed.connect(_refresh)
		_atelier.source_requested.connect(source_requested.emit)
	_atelier.open(_state)


func is_sheet_open() -> bool:
	return _sheet.visible


func close_sheet() -> void:
	_sheet.hide()


## The rows of the open sheet, in order.
func get_sheet_rows() -> Array[Control]:
	var rows: Array[Control] = []
	for child in _sheet_list.get_children():
		rows.append(child)
	return rows


## The items of `slot`, best rarity then forge first; the worn one says so and can be removed.
func open_slot(slot: String) -> void:
	_open_sheet(tr("gear.slot.%s" % slot))
	var worn: Variant = _state.get_equipped().get(slot)
	var worn_stats: Dictionary = {} if worn == null else _rules.item_stats(worn)
	var items := _state.get_gear().filter(
			func(item: Dictionary) -> bool: return _rules.slot_of(item["model"]) == slot)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var rank_a := PlayerState.GEAR_RARITIES.find(a["rarity"])
		var rank_b := PlayerState.GEAR_RARITIES.find(b["rarity"])
		return rank_a > rank_b if rank_a != rank_b else a["plus"] > b["plus"])
	for item: Dictionary in items:
		var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
		_sheet_list.add_child(_item_row(item, key, key == worn, worn_stats))
	if items.is_empty():
		_sheet_list.add_child(_note(tr("ui.conteur.no_item")))


func open_appearance() -> void:
	_open_sheet(tr("ui.conteur.appearance"))
	for look in _rules.looks(_state):
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 48)
		button.text = tr("ui.conteur.look.%s" % look)
		button.disabled = look == _state.get_appearance()
		button.set_meta(&"look", look)
		button.pressed.connect(func() -> void:
			_rules.set_appearance(_state, look, clock.call())
			_sheet.hide())
		_sheet_list.add_child(button)


func _equip(item: Dictionary) -> void:
	_rules.equip(_state, item["model"], item["rarity"], item["plus"], clock.call())
	_sheet.hide()
	_refresh()
	_stage.bounce()


func _unequip(slot: String) -> void:
	_rules.unequip(_state, slot, clock.call())
	_sheet.hide()
	_refresh()


func _refresh() -> void:
	_atelier_alert.visible = AtelierScreen.has_fusion(_state, _rules)
	var equipped := _state.get_equipped()
	for slot: String in _tiles:
		_tiles[slot].show_item(equipped.get(slot))
	_stage.set_look(_state.get_appearance())
	_stage.set_equipped(equipped)
	var aura := _rules.aura_rarity(equipped)
	_stage.set_aura(aura, aura != "" and aura != _stage.get_aura_rarity() and _shown)
	_shown = true
	_show_effects(equipped)


func _show_effects(equipped: Dictionary) -> void:
	for line in _effects.get_children():
		_effects.remove_child(line)
		line.queue_free()
	for slot: String in PlayerState.GEAR_SLOTS:
		var key: Variant = equipped.get(slot)
		var parts: Dictionary = {} if key == null else _rules.item_parts(key)
		if not parts.is_empty():
			_effects.add_child(GearLines.sentence(str(key).get_slice(":", 0), parts))
	var bonus := _state.get_storyteller_bonus(_rules)
	if bonus.is_empty():
		var note := _note(tr("ui.conteur.no_bonus"))
		note.name = "Empty"
		_effects.add_child(note)
		return
	var texts := PackedStringArray()
	for stat: String in bonus["main"]:
		texts.append(stat_text(stat, bonus["main"][stat]))
	var stats := _note(tr("ui.conteur.main_stats") % ", ".join(texts))
	stats.name = "Stats"
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	stats.add_theme_color_override(&"font_color", UiPalette.TEXT_DIM)
	_effects.add_child(stats)


func _build_info() -> Button:
	var info := Button.new()
	info.theme_type_variation = &"RoundButton"
	info.name = "Info"
	info.text = "i"
	info.custom_minimum_size = Vector2(48, 48)
	info.pressed.connect(func() -> void: InfoTooltip.show_term(self, "storyteller_bonus"))
	return info


func _build_bonus_block() -> Control:
	var block := PanelContainer.new()
	block.theme_type_variation = &"Card"
	block.name = "Effects"
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 2)
	block.add_child(column)
	var title := Label.new()
	title.text = tr("ui.conteur.effects")
	title.theme_type_variation = &"SectionLabel"
	column.add_child(title)
	var scroll := ScrollContainer.new()
	resized.connect(func() -> void:
		scroll.custom_minimum_size.y = clampf(
				EFFECTS_HEIGHT + size.y - SHORT_HEIGHT, EFFECTS_HEIGHT, EFFECTS_TALL))
	scroll.custom_minimum_size.y = EFFECTS_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_effects.size_flags_horizontal = SIZE_EXPAND_FILL
	_effects.add_theme_constant_override(&"separation", 2)
	scroll.add_child(_effects)
	return block


static func stat_text(stat: String, value: int) -> String:
	return GearLines.stat_text(stat, value)


func _item_row(item: Dictionary, key: String, worn: bool, worn_stats: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.set_meta(&"key", key)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	card.add_child(column)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	column.add_child(line)
	var icon := ItemIcon.from_key(_rules.slot_of(item["model"]), key)
	icon.name = "Icon"
	line.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	line.add_child(words)
	var heading := Label.new()
	heading.name = "Name"
	heading.text = "%s · %s +%d" % [tr("gear.%s.name" % item["model"]),
			tr("gear.rarity.%s" % item["rarity"]), item["plus"]]
	heading.add_theme_color_override(&"font_color", RARITY_COLORS[item["rarity"]])
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(heading)
	var parts := _rules.item_parts(key)
	words.add_child(GearLines.main_stat(parts))
	column.add_child(GearLines.sentence(item["model"], parts))
	column.add_child(GearLines.best_for(item["model"]))
	if not worn:
		column.add_child(GearLines.compare(worn_stats, _rules.item_stats(key)))
	var button := Button.new()
	button.name = "Action"
	button.text = tr("ui.conteur.unequip" if worn else "ui.conteur.equip")
	button.custom_minimum_size = Vector2(120, 48)
	button.size_flags_horizontal = SIZE_SHRINK_END
	if worn:
		button.pressed.connect(_unequip.bind(_rules.slot_of(item["model"])))
	else:
		button.pressed.connect(_equip.bind(item))
	column.add_child(button)
	return card


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## The island, centred in the room left above the slots.
func _build_stage() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size.y = STAGE_MIN_HEIGHT
	holder.size_flags_vertical = SIZE_EXPAND_FILL
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.add_child(_stage)
	_stage.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	# A short screen: the island comes down, its rocks behind the slots, rather than leave by the top.
	var keep_below_top := func() -> void:
		var centred := (holder.size.y - StorytellerIslet.SIZE.y) / 2.0
		_stage.position.y = maxf(centred,
				StorytellerIslet.CROP - holder.global_position.y + global_position.y)
	holder.item_rect_changed.connect(keep_below_top, CONNECT_DEFERRED)
	_stage.item_rect_changed.connect(_sky.queue_redraw)
	holder.item_rect_changed.connect(_sky.queue_redraw)
	# The island is as wide as the screen: it takes back the column's side margins.
	var edges := MarginContainer.new()
	edges.size_flags_vertical = SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		edges.add_theme_constant_override("margin_%s" % side, -int(ScreenTemplate.MARGIN))
	edges.add_child(holder)
	return edges


## The five slots in one row.
func _build_slots() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 6)
	for slot: String in PlayerState.GEAR_SLOTS:
		var tile := GearTile.new(slot)
		tile.button.pressed.connect(open_slot.bind(slot))
		row.add_child(tile)
		_tiles[slot] = tile
	return row


## Where the sky ends, from the top of the screen.
func get_sky_bottom() -> float:
	return _slots.global_position.y - _sky.global_position.y + SKY_UNDER_SLOTS


## The sky sits behind the title, the island and the top of the slots, still; its mist carries on
## in mirror as far as needed and fades out, whatever the screen's height.
func _draw_sky() -> void:
	var top := _stage.global_position.y - _sky.global_position.y + SKY_TOP
	var left := roundf((_sky.size.x - SKY.get_width() * SKY_SCALE) / 2.0)
	var bottom := get_sky_bottom()
	AmbiancePicture.cover(_sky, SKY, Vector2(left, top), Vector2(_sky.size.x, bottom), SKY_SCALE)
	var clear := Color(UiPalette.BACKGROUND, 0.0)
	_sky.draw_polygon(PackedVector2Array([Vector2(0, bottom - SKY_FADE),
			Vector2(_sky.size.x, bottom - SKY_FADE), Vector2(_sky.size.x, bottom),
			Vector2(0, bottom)]), PackedColorArray(
			[clear, clear, UiPalette.BACKGROUND, UiPalette.BACKGROUND]))
	# The mirrored strips reach past the end.
	_sky.draw_rect(Rect2(0, bottom, _sky.size.x, maxf(_sky.size.y - bottom, 0.0)),
			UiPalette.BACKGROUND)


func _open_sheet(title: String) -> void:
	for child in _sheet_list.get_children():
		_sheet_list.remove_child(child)
		child.queue_free()
	_sheet_title.text = title
	_sheet.show()


func _build_sheet() -> void:
	_sheet.color = Color(0, 0, 0, 0.6)
	_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sheet.mouse_filter = MOUSE_FILTER_STOP
	_sheet.hide()
	add_child(_sheet)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Card"
	panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, int(ScreenTemplate.MARGIN))
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	_sheet.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	_sheet_title.theme_type_variation = &"SectionLabel"
	_sheet_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_sheet_title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, SHEET_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_sheet_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_sheet_list.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_sheet_list)
	var close := Button.new()
	close.text = tr("ui.letter.close")
	close.custom_minimum_size = Vector2(0, 48)
	close.pressed.connect(close_sheet)
	column.add_child(close)
