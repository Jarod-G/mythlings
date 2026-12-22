class_name GearCollectionView
extends RefCounted
## The cards of the gear Collection (#776): how much is found, the reward of each rarity and one
## card per model with its five frames. Display only: StorytellerGear gives rules and numbers.

const CELL := Vector2(52, 52)
const ICON_MARGIN := 8
const SHADOW := Color(0, 0, 0, 0.7)
const SMALL_SIZE := 13

var _rules: StorytellerGear
var _done: Array


func _init(rules: StorytellerGear, state: PlayerState) -> void:
	_rules = rules
	_done = state.get_gear_collection()


## "Objets trouvés 13 / 75" and its bar.
func found_card() -> PanelContainer:
	var card := _panel(UiPalette.PANEL_LIGHT)
	card.name = "Found"
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	card.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	var total := _rules.models().size() * PlayerState.GEAR_RARITIES.size()
	var title := _label(card.tr("ui.atelier.found"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var count := _label(card.tr("ui.dailies.progress") % [_done.size(), total])
	count.name = "Count"
	line.add_child(count)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.theme_type_variation = &"EnergyBar"
	bar.max_value = total
	bar.value = _done.size()
	column.add_child(bar)
	return card


## One column per rarity, its amounts; a tap gives the whole reward.
func reward_card() -> PanelContainer:
	var card := _panel(UiPalette.PANEL_LIGHT)
	card.name = "Rewards"
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	card.add_child(column)
	var caption := _label(card.tr("ui.atelier.first_reward"), SMALL_SIZE)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(caption)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 2)
	column.add_child(row)
	for rarity: String in PlayerState.GEAR_RARITIES:
		row.add_child(_reward_column(card, rarity))
	return card


func _reward_column(card: Control, rarity: String) -> Button:
	var reward := _rules.collection_reward(rarity)
	var button := Button.new()
	button.name = rarity
	button.flat = true
	button.custom_minimum_size = Vector2(60, 76)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.alignment = BoxContainer.ALIGNMENT_BEGIN
	lines.add_theme_constant_override(&"separation", 0)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(lines)
	var title := _label(card.tr("ui.atelier.rarity_short.%s" % rarity), SMALL_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The light tone of the frames' palette.
	title.add_theme_color_override(&"font_color", ConteurSprite.PALETTES[rarity][2])
	lines.add_child(title)
	var parts := PackedStringArray()
	var full := PackedStringArray()
	for currency: String in ["cloth", "mist_thread"]:
		if reward.get(currency, 0) > 0:
			parts.append("{%s} %d" % [currency, reward[currency]])
			full.append("%d %s" % [reward[currency], card.tr("gear.%s.name" % currency)])
	if reward.get("look", "") != "":
		full.append(card.tr("ui.atelier.look_reward")
				% card.tr("ui.conteur.look.%s" % reward["look"]))
	for part in parts:
		var amount := CostLabel.new()
		amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
		amount.add_theme_font_size_override(&"normal_font_size", SMALL_SIZE)
		amount.show_cost(part)
		lines.add_child(amount)
	if reward.get("look", "") != "":
		var outfit := _label(card.tr("ui.atelier.outfit"), SMALL_SIZE)
		outfit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(outfit)
	button.pressed.connect(func() -> void:
		InfoTooltip.show_text(button, button.tr("gear.rarity.%s" % rarity), "\n".join(full)))
	return button


## The model's card: "3 / 5", a green frame once complete, found rarities lit.
func model_card(model: String) -> PanelContainer:
	var got := PlayerState.GEAR_RARITIES.filter(
			func(rarity: String) -> bool: return "%s:%s" % [model, rarity] in _done).size()
	var complete := got == PlayerState.GEAR_RARITIES.size()
	var card := _panel(UiPalette.SECONDARY if complete else UiPalette.PANEL_LIGHT)
	card.set_meta(&"key", model)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	card.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	var title := _label(card.tr("gear.%s.name" % model))
	title.name = "Name"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var count := _label(card.tr("ui.dailies.progress") % [got, PlayerState.GEAR_RARITIES.size()])
	count.name = "Count"
	if complete:
		count.add_theme_color_override(&"font_color", UiPalette.SECONDARY)
	line.add_child(count)
	var cells := HBoxContainer.new()
	cells.alignment = BoxContainer.ALIGNMENT_CENTER
	cells.add_theme_constant_override(&"separation", 10)
	column.add_child(cells)
	for rarity: String in PlayerState.GEAR_RARITIES:
		cells.add_child(_cell(model, rarity, "%s:%s" % [model, rarity] in _done))
	return card


func _cell(model: String, rarity: String, found: bool) -> Button:
	var slot := _rules.slot_of(model)
	var button := Button.new()
	button.name = rarity
	button.set_meta(&"found", found)
	button.custom_minimum_size = CELL
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var color := GearTile.rarity_color(rarity) if found else UiPalette.PANEL_LIGHT
	var frame := StyleBoxFlat.new()
	frame.bg_color = UiPalette.BACKGROUND.lerp(color, 0.18) if found else UiPalette.BACKGROUND
	frame.border_color = color
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(8)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		button.add_theme_stylebox_override(state, frame)
	var art := TextureRect.new()
	art.texture = ItemIcon.art(model, slot)
	if art.texture == null:
		art.texture = GearTile.glyph_texture(slot, ConteurSprite.PALETTES[rarity][2])
	elif found:
		art.material = ItemIcon.rarity_material(rarity)
	if not found:
		art.modulate = SHADOW
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE,
			ICON_MARGIN)
	button.add_child(art)
	button.pressed.connect(func() -> void:
		InfoTooltip.show_text(button, button.tr("gear.%s.name" % model), "%s\n%s" % [
				button.tr("gear.rarity.%s" % rarity), _cell_text(button, model, rarity, found)]))
	button.accessibility_name = "%s %s" % [button.tr("gear.%s.name" % model),
			button.tr("gear.rarity.%s" % rarity)]
	return button


## Its stats once found, else how to get it.
func _cell_text(from: Control, model: String, rarity: String, found: bool) -> String:
	if found:
		var stats := _rules.item_stats(PlayerState.gear_key(model, rarity, 0))
		var texts := PackedStringArray()
		for stat: String in stats:
			texts.append(StorytellerScreen.stat_text(stat, stats[stat]))
		return ", ".join(texts)
	var index := PlayerState.GEAR_RARITIES.find(rarity)
	if index == 0:
		return from.tr("ui.atelier.get_by_craft")
	var below: String = PlayerState.GEAR_RARITIES[index - 1]
	return from.tr("ui.atelier.get_by_fusion") % [_rules.fusion_count(below),
			from.tr("gear.rarity.%s" % below)]


static func _panel(border: Color) -> PanelContainer:
	var card := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = UiPalette.PANEL
	frame.border_color = border
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(12)
	frame.set_content_margin_all(8)
	card.add_theme_stylebox_override(&"panel", frame)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	return card


static func _label(text: String, size := 0) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size > 0:
		label.add_theme_font_size_override(&"font_size", size)
	return label
