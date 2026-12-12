class_name StorytellerScreen
extends Control
## The Conteur tab (E16-9): the Storyteller in the middle, the 5 gear slots around them, the team
## bonus under them; a tap on a slot opens the items that fit it, compared with the worn one.
## Display only: every rule is StorytellerGear's.

## "Équipe": the team screen, until E16-11 moves it.
signal team_requested
## The Atelier sends the player to farm `currency`.
signal source_requested(currency: String)

const SPRITE := "res://assets/sprites/storyteller/base_default_south.png"
const SPRITE_SIZE := Vector2(144, 144)
const SLOT_SIZE := Vector2(96, 72)
const SHEET_HEIGHT := 320.0
const STAGE_SIZE := Vector2(344, 328)
## Top left of each slot on the stage.
const SLOT_POSITIONS := {
	"hat": Vector2(124, 0),
	"robe": Vector2(0, 76),
	"cape": Vector2(248, 76),
	"boots": Vector2(0, 232),
	"grimoire": Vector2(248, 232),
}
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
var _loader: DataLoader
var _slot_buttons := {}  # slot -> Button
var _bonus_label := Label.new()
var _sheet := ColorRect.new()
var _sheet_title := Label.new()
var _sheet_list := VBoxContainer.new()
var _team_button := Button.new()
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
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(ScreenTemplate.MARGIN))
	column.add_theme_constant_override(&"separation", 8)
	add_child(column)
	var title := Label.new()
	title.text = tr("ui.conteur.title")
	title.theme_type_variation = &"SectionLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(_build_stage())
	var bonus_line := HBoxContainer.new()
	bonus_line.add_theme_constant_override(&"separation", 8)
	column.add_child(bonus_line)
	_bonus_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_bonus_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bonus_line.add_child(_bonus_label)
	var help := Button.new()
	help.text = "?"
	help.custom_minimum_size = Vector2(48, 48)
	help.pressed.connect(func() -> void: InfoTooltip.show_term(self, "storyteller_bonus"))
	bonus_line.add_child(help)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override(&"separation", 8)
	column.add_child(actions)
	for pair: Array in [[_appearance_button, "ui.conteur.appearance"], [_atelier_button, "ui.atelier.title"],
			[_team_button, "ui.conteur.team"]]:
		var button: Button = pair[0]
		button.text = tr(pair[1])
		button.custom_minimum_size = Vector2(104, 48)
		actions.add_child(button)
	_team_button.pressed.connect(func() -> void: team_requested.emit())
	_appearance_button.pressed.connect(open_appearance)
	_atelier_button.pressed.connect(open_atelier)
	_atelier_alert = Badge.attach_alert(_atelier_button)
	_build_sheet()


func show_state(state: PlayerState) -> void:
	_state = state
	_sheet.hide()
	if _atelier:
		_atelier.hide()
	_refresh()


func get_slot_button(slot: String) -> Button:
	return _slot_buttons[slot]


func get_team_button() -> Button:
	return _team_button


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
	return _bonus_label.text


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


func _unequip(slot: String) -> void:
	_rules.unequip(_state, slot, clock.call())
	_sheet.hide()
	_refresh()


func _refresh() -> void:
	_atelier_alert.visible = AtelierScreen.has_fusion(_state, _rules)
	var equipped := _state.get_equipped()
	for slot: String in _slot_buttons:
		var button: Button = _slot_buttons[slot]
		var worn: Variant = equipped.get(slot)
		if worn == null:
			button.text = "+\n%s" % tr("gear.slot.%s" % slot)
			button.remove_theme_color_override(&"font_color")
			continue
		var parts: PackedStringArray = str(worn).split(":")
		button.text = "%s +%s\n%s" % [tr("gear.slot.%s" % slot), parts[2], tr("gear.rarity.%s" % parts[1])]
		button.add_theme_color_override(&"font_color", RARITY_COLORS[parts[1]])
	var bonus := _state.get_storyteller_bonus(_rules)
	if bonus.is_empty():
		_bonus_label.text = tr("ui.conteur.no_bonus")
		return
	var stats := _rules.item_stats_of(bonus)
	var texts := PackedStringArray()
	for stat: String in stats:
		texts.append(stat_text(stat, stats[stat]))
	_bonus_label.text = tr("ui.conteur.team_bonus") % ", ".join(texts)


## "ATQ +4 %": shares come in per mille, the flat effects as points.
static func stat_text(stat: String, value: int) -> String:
	var number := str(value) if stat in StorytellerGear.FLAT_EFFECTS else "%s %%" % String.num(value / 10.0, 1).trim_suffix(".0")
	return "%s %s%s" % [TranslationServer.translate("gear.stat.%s" % stat), "+" if value >= 0 else "", number]


func _item_row(item: Dictionary, key: String, worn: bool, worn_stats: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.set_meta(&"key", key)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	card.add_child(line)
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


func _build_stage() -> Control:
	var stage := Control.new()
	stage.custom_minimum_size = STAGE_SIZE
	stage.size_flags_horizontal = SIZE_SHRINK_CENTER
	var sprite := TextureRect.new()
	sprite.texture = load(SPRITE)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = (STAGE_SIZE - SPRITE_SIZE) / 2.0
	sprite.size = SPRITE_SIZE
	stage.add_child(sprite)
	for slot: String in SLOT_POSITIONS:
		var button := Button.new()
		button.position = SLOT_POSITIONS[slot]
		button.size = SLOT_SIZE
		button.clip_text = true
		button.add_theme_font_size_override(&"font_size", 13)
		button.pressed.connect(open_slot.bind(slot))
		stage.add_child(button)
		_slot_buttons[slot] = button
	return stage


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
