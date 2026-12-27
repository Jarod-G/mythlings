class_name StorytellerScreen
extends Control
## The Conteur tab (E16-9): the Storyteller in the middle, the 5 gear slots around them, the team
## bonus under them; a tap on a slot opens the items that fit it, compared with the worn one.
## Display only: every rule is StorytellerGear's.

## The Atelier sends the player to farm `currency`.
signal source_requested(currency: String)

const SHEET_HEIGHT := 320.0
## The least room of the island: with a long bonus list it overflows it a little (#946).
const STAGE_MIN_HEIGHT := 180.0
## Stats that have an icon; the others say their name in their chip.
const ICON_STATS: Array[String] = ["hp", "atk", "def", "spd"]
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
var _chips := HFlowContainer.new()
var _no_bonus := Label.new()
var _bonus_text := ""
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


## One chip per stat of the team bonus.
func get_chips() -> Array[Control]:
	var chips: Array[Control] = []
	for child in _chips.get_children():
		chips.append(child)
	return chips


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


func get_bonus_text() -> String:
	return _bonus_text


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
	var worn_stats := {} if worn == null else _rules.item_stats(worn)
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
	var bonus := _state.get_storyteller_bonus(_rules)
	for chip in _chips.get_children():
		_chips.remove_child(chip)
		chip.queue_free()
	if bonus.is_empty():
		_bonus_text = tr("ui.conteur.no_bonus")
		_no_bonus.text = _bonus_text
		_no_bonus.show()
		return
	_no_bonus.hide()
	var stats := _rules.item_stats_of(bonus)
	var texts := PackedStringArray()
	for stat: String in stats:
		texts.append(stat_text(stat, stats[stat]))
		_chips.add_child(_chip(stat, stats[stat]))
	_bonus_text = tr("ui.conteur.team_bonus") % ", ".join(texts)


## An icon and a value, or the stat's name and its value when it has no icon.
func _chip(stat: String, value: int) -> Control:
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"Chip"
	var box := chip.get_theme_stylebox(&"panel", &"Chip").duplicate() as StyleBoxFlat
	box.set_content_margin_all(0)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	chip.add_theme_stylebox_override(&"panel", box)
	chip.set_meta(&"stat", stat)
	chip.tooltip_text = tr("gear.stat.%s" % stat)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 4)
	chip.add_child(line)
	var icon := UiIcons.texture("stat_" + stat) if stat in ICON_STATS else null
	if icon != null:
		var picture := TextureRect.new()
		picture.texture = icon
		picture.stretch_mode = TextureRect.STRETCH_KEEP
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		line.add_child(picture)
	var label := Label.new()
	label.theme_type_variation = &"SmallLabel"
	label.add_theme_font_size_override(&"font_size", 11)
	label.text = _value_text(value, stat) if icon != null 			else "%s %s" % [tr("gear.stat_short.%s" % stat), _value_text(value, stat)]
	line.add_child(label)
	return chip


func _build_bonus_block() -> Control:
	var block := PanelContainer.new()
	block.theme_type_variation = &"Card"
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	block.add_child(line)
	_chips.size_flags_horizontal = SIZE_EXPAND_FILL
	_chips.add_theme_constant_override(&"h_separation", 4)
	_chips.add_theme_constant_override(&"v_separation", 4)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	stack.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(stack)
	_no_bonus.theme_type_variation = &"SmallLabel"
	_no_bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_no_bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_no_bonus)
	stack.add_child(_chips)
	var info := Button.new()
	info.theme_type_variation = &"RoundButton"
	info.name = "Info"
	info.text = "i"
	info.custom_minimum_size = Vector2(44, 44)
	info.size_flags_vertical = SIZE_SHRINK_CENTER
	info.pressed.connect(func() -> void: InfoTooltip.show_term(self, "storyteller_bonus"))
	line.add_child(info)
	return block


## "ATQ +4 %": shares come in per mille, the flat effects as points.
static func stat_text(stat: String, value: int) -> String:
	return "%s %s" % [TranslationServer.translate("gear.stat.%s" % stat), _value_text(value, stat)]


## "+2,6 %": French decimal comma.
static func _value_text(value: int, stat: String) -> String:
	var number := str(value) if stat in StorytellerGear.FLAT_EFFECTS \
			else "%s %%" % String.num(value / 10.0, 1).trim_suffix(".0").replace(".", ",")
	return "%s%s" % ["+" if value >= 0 else "", number]


func _item_row(item: Dictionary, key: String, worn: bool, worn_stats: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.set_meta(&"key", key)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	card.add_child(line)
	var icon := ItemIcon.from_key(_rules.slot_of(item["model"]), key)
	icon.name = "Icon"
	line.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(words)
	var heading := Label.new()
	heading.name = "Name"
	heading.text = "%s · %s +%d" % [tr("gear.%s.name" % item["model"]),
			tr("gear.rarity.%s" % item["rarity"]), item["plus"]]
	heading.add_theme_color_override(&"font_color", RARITY_COLORS[item["rarity"]])
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(heading)
	var stats := _rules.item_stats(key)
	for stat: String in stats:
		var stat_line := _note(stat_text(stat, stats[stat]))
		stat_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(stat_line)
	if not worn:
		for stat: String in _merged(stats, worn_stats):
			var delta: int = stats.get(stat, 0) - worn_stats.get(stat, 0)
			if delta == 0:
				continue
			var delta_line := _note(tr("ui.conteur.delta") % stat_text(stat, delta))
			delta_line.name = "Delta_" + stat
			delta_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			delta_line.add_theme_color_override(&"font_color",
					UiPalette.SECONDARY if delta > 0 else UiPalette.DANGER)
			words.add_child(delta_line)
	var button := Button.new()
	button.name = "Action"
	button.text = tr("ui.conteur.unequip" if worn else "ui.conteur.equip")
	button.custom_minimum_size = Vector2(96, 48)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	if worn:
		button.pressed.connect(_unequip.bind(_rules.slot_of(item["model"])))
	else:
		button.pressed.connect(_equip.bind(item))
	line.add_child(button)
	return card


static func _merged(a: Dictionary, b: Dictionary) -> Array:
	var keys := a.keys()
	for key: String in b:
		if not key in keys:
			keys.append(key)
	return keys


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
