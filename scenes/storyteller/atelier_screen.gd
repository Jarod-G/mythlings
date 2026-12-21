class_name AtelierScreen
extends Control
## The Atelier (E16-10): craft, fusion, forge, recycle and the collection book. Display only: every
## rule and number comes from StorytellerGear; an action is previewed before it is confirmed.

signal closed
## The player wants to farm `currency`.
signal source_requested(currency: String)
## The gear changed.
signal gear_changed

const TABS: Array[String] = ["craft", "fuse", "forge", "recycle", "collection"]
const BUTTON_SIZE := Vector2(96, 48)

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _state: PlayerState
var _rules: StorytellerGear
var _power: TeamPower
var _tabs := FilterChips.new()
var _chips := {}  # currency -> CurrencyChip
var _list := VBoxContainer.new()
var _popup: GamePopup


func setup(loader: DataLoader) -> void:
	_rules = StorytellerGear.load_from(loader)
	var tables := {}
	for table: String in ["monsters", "skills", "balance", "awakening", "relic_stats"]:
		tables[table] = loader.load_table(table)
	_power = TeamPower.new(loader, tables)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = UiPalette.BACKGROUND
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(ScreenTemplate.MARGIN))
	column.add_theme_constant_override(&"separation", 8)
	add_child(column)
	var title := Label.new()
	title.text = tr("ui.atelier.title")
	title.theme_type_variation = &"SectionLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var owned := HBoxContainer.new()
	owned.alignment = BoxContainer.ALIGNMENT_CENTER
	owned.add_theme_constant_override(&"separation", 8)
	column.add_child(owned)
	for currency: String in ["gold", "cloth", "mist_thread"]:
		var chip := CurrencyChip.new()
		owned.add_child(chip)
		_chips[currency] = chip
	column.add_child(_tabs)
	for tab in TABS:
		_tabs.add_chip(tab, tr("ui.atelier.tab.%s" % tab))
	_tabs.chosen.connect(func(_id: String) -> void: _refresh())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_list)
	var back := Button.new()
	back.text = tr("ui.campaign.back")
	back.custom_minimum_size = Vector2(0, 48)
	back.pressed.connect(func() -> void:
		hide()
		closed.emit())
	column.add_child(back)


func open(state: PlayerState, tab := "craft") -> void:
	_state = state
	_close_popup()
	show()
	open_tab(tab)


func open_tab(tab: String) -> void:
	_tabs.select(tab)
	_refresh()


func get_tabs() -> FilterChips:
	return _tabs


## The rows of the open tab, in order.
func get_rows() -> Array[Control]:
	var rows: Array[Control] = []
	for child in _list.get_children():
		rows.append(child)
	return rows


## The row of the model or stack `key`, null when the tab has none.
func get_row(key: String) -> Control:
	for row in get_rows():
		if row.get_meta(&"key", "") == key:
			return row
	return null


func get_popup() -> GamePopup:
	return _popup


## "Fusions possibles" for the Atelier button.
static func has_fusion(state: PlayerState, rules: StorytellerGear) -> bool:
	for item: Dictionary in state.get_gear():
		var rarity: String = item["rarity"]
		if rules.next_rarity(rarity) != "" \
				and _available(state, item["model"], rarity) >= rules.fusion_count(rarity):
			return true
	return false


static func _available(state: PlayerState, model: String, rarity: String) -> int:
	var total := 0
	for plus in PlayerState.GEAR_PLUS_MAX + 1:
		total += state.get_gear_available(model, rarity, plus)
	return total


func _refresh() -> void:
	for currency: String in _chips:
		_chips[currency].show_amount(currency, _state.get_currency(currency))
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	match _tabs.get_selected():
		"craft":
			_show_craft()
		"fuse":
			_show_fuse()
		"forge":
			_show_forge()
		"recycle":
			_show_recycle()
		"collection":
			_show_collection()
	AudioDirector.of(self).attach_buttons.call_deferred(self)


func _show_craft() -> void:
	for slot: String in PlayerState.GEAR_SLOTS:
		_list.add_child(_note(tr("gear.slot.%s" % slot)))
		for model: String in _rules.models():
			if _rules.slot_of(model) != slot:
				continue
			var card := _card(model, tr("gear.%s.name" % model), "common")
			_add_cost(card, _rules.recipe(model))
			_add_action(card, "ui.atelier.craft", _rules.recipe(model),
					{"action": "craft", "model": model})


func _show_fuse() -> void:
	var stacks := {}  # "model:rarity" -> {model, rarity}
	for item: Dictionary in _state.get_gear():
		if _rules.next_rarity(item["rarity"]) != "":
			stacks["%s:%s" % [item["model"], item["rarity"]]] = item
	var possible := 0
	for key: String in stacks:
		var model: String = stacks[key]["model"]
		var rarity: String = stacks[key]["rarity"]
		var owned := _available(_state, model, rarity)
		var needed := _rules.fusion_count(rarity)
		var card := _card(key, tr("gear.%s.name" % model), rarity)
		var into := tr("gear.rarity.%s" % _rules.next_rarity(rarity))
		card.add_child(_note(tr("ui.atelier.fusion_line") % [owned, needed, into]))
		var button := _button("ui.atelier.fuse")
		button.disabled = owned < needed
		if button.disabled:
			card.add_child(_reason(tr("ui.atelier.need_copies") % (needed - owned)))
		else:
			possible += 1
		button.pressed.connect(_confirm.bind({"action": "fuse", "model": model, "rarity": rarity}))
		card.add_child(button)
	if stacks.is_empty():
		_list.add_child(_note(tr("ui.atelier.empty_fuse")))
		return
	var all := _button("ui.atelier.fuse_all")
	all.name = "FuseAll"
	all.disabled = possible == 0
	all.pressed.connect(_fuse_all)
	_list.add_child(all)
	_list.move_child(all, 0)


func _show_forge() -> void:
	var milestones := _rules.milestone_levels()
	for item: Dictionary in _state.get_gear():
		var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
		var next: int = item["plus"] + 1
		var card := _card(key, _item_name(item), item["rarity"])
		card.add_child(_note(_stats_text(_rules.item_stats(key))))
		var button := _button("ui.atelier.forge")
		var cost := _rules.forge_cost(next)
		if cost.is_empty():
			button.disabled = true
			card.add_child(_reason(tr("ui.atelier.forge_max")))
			card.add_child(button)
			continue
		var ahead := milestones.filter(func(level: int) -> bool: return level >= next)
		if not ahead.is_empty():
			var names := ahead.map(func(level: int) -> String: return "+%d" % level)
			card.add_child(_note(tr("ui.atelier.milestones") % ", ".join(names)))
		_add_cost(card, cost)
		_add_action(card, "ui.atelier.forge", cost, {"action": "forge", "model": item["model"],
				"rarity": item["rarity"], "plus": item["plus"]}, button)
	if _list.get_child_count() == 0:
		_list.add_child(_note(tr("ui.atelier.empty")))


func _show_recycle() -> void:
	for item: Dictionary in _state.get_gear():
		var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
		var card := _card(key, "%s ×%d" % [_item_name(item), item["count"]], item["rarity"])
		card.add_child(_note(tr("ui.atelier.gives") % _amounts(
				_rules.recycle_value(item["rarity"], item["plus"]))))
		var button := _button("ui.atelier.recycle")
		button.disabled = _state.get_gear_available(item["model"], item["rarity"], item["plus"]) == 0
		if button.disabled:
			card.add_child(_reason(tr("ui.atelier.worn")))
		button.pressed.connect(_confirm.bind({"action": "recycle", "model": item["model"],
				"rarity": item["rarity"], "plus": item["plus"]}))
		card.add_child(button)
	if _list.get_child_count() == 0:
		_list.add_child(_note(tr("ui.atelier.empty")))


func _show_collection() -> void:
	var done := _state.get_gear_collection()
	var total := _rules.models().size() * PlayerState.GEAR_RARITIES.size()
	_list.add_child(_note(tr("ui.atelier.collection_count") % [done.size(), total]))
	for rarity: String in PlayerState.GEAR_RARITIES:
		var reward := _rules.collection_reward(rarity)
		var text := _amounts(reward)
		if reward.get("look", "") != "":
			var look := tr("ui.atelier.look_reward") % tr("ui.conteur.look.%s" % reward["look"])
			text = look if text == "" else "%s, %s" % [text, look]
		var line := _note("%s : %s" % [tr("gear.rarity.%s" % rarity), text])
		line.add_theme_color_override(&"font_color", StorytellerScreen.RARITY_COLORS[rarity])
		_list.add_child(line)
	for model: String in _rules.models():
		var card := _card(model, tr("gear.%s.name" % model), "common")
		var marks := HFlowContainer.new()
		for rarity: String in PlayerState.GEAR_RARITIES:
			var got := "%s:%s" % [model, rarity] in done
			var mark := Label.new()
			mark.name = rarity
			mark.theme_type_variation = &"SmallLabel"
			mark.text = ("• " if got else "– ") + tr("gear.rarity.%s" % rarity)
			mark.add_theme_color_override(&"font_color",
					StorytellerScreen.RARITY_COLORS[rarity] if got else UiPalette.TEXT_DIM)
			marks.add_child(mark)
		card.add_child(marks)


## The stats before and after and the team power gain, then the action on a second tap.
func _confirm(action: Dictionary) -> void:
	var preview := _rules.preview(_state, action, _power, clock.call())
	if not preview["errors"].is_empty():
		return
	var popup := _open_popup(tr("ui.atelier.confirm.%s" % action["action"]))
	if action["action"] != "recycle":
		var before := _rules.item_stats_of(preview["before"])
		var after := _rules.item_stats_of(preview["after"])
		for stat: String in StorytellerScreen._merged(before, after):
			if before.get(stat, 0) != after.get(stat, 0):
				popup.add_content(_note("%s » %s" % [
						StorytellerScreen.stat_text(stat, before.get(stat, 0)),
						StorytellerScreen.stat_text(stat, after.get(stat, 0))]))
	var delta: int = preview["power_delta"]
	var power := _note(tr("ui.atelier.power") % ("%s%d" % ["+" if delta >= 0 else "", delta]))
	power.name = "Power"
	power.add_theme_color_override(&"font_color",
			UiPalette.SECONDARY if delta >= 0 else UiPalette.DANGER)
	popup.add_content(power)
	popup.add_button(tr("ui.atelier.confirm"), true).pressed.connect(_apply.bind(action))
	popup.add_button(tr("ui.atelier.cancel")).pressed.connect(_close_popup)


func _apply(action: Dictionary) -> void:
	_close_popup()
	var now: int = clock.call()
	var model: String = action["model"]
	var rarity: String = action.get("rarity", "")
	var plus: int = action.get("plus", 0)
	var before := _counts()
	var errors: PackedStringArray
	match action["action"]:
		"craft":
			errors = _rules.craft(_state, model, now)
		"fuse":
			errors = _rules.fuse(_state, model, rarity, now)
		"forge":
			errors = _rules.forge(_state, model, rarity, plus, now)
		"recycle":
			errors = _rules.recycle(_state, model, rarity, plus, now)
	_refresh()
	if not errors.is_empty():
		return
	gear_changed.emit()
	if action["action"] != "recycle":
		_reveal(action["action"], _made(before))


## Item key -> count.
func _counts() -> Dictionary:
	var counts := {}
	for item: Dictionary in _state.get_gear():
		counts[PlayerState.gear_key(item["model"], item["rarity"], item["plus"])] = item["count"]
	return counts


## The item an action just added, {} when none.
func _made(before: Dictionary) -> Dictionary:
	for item: Dictionary in _state.get_gear():
		var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
		if item["count"] > before.get(key, 0):
			return item
	return {}


## The new item, popping in its rarity color, with a button to wear it.
func _reveal(action: String, item: Dictionary) -> void:
	if item.is_empty():
		return
	var popup := _open_popup(tr("ui.atelier.done.%s" % action))
	var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
	var icon := ItemIcon.from_key(_rules.slot_of(item["model"]), key)
	icon.name = "Icon"
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	popup.add_content(icon)
	var heading := _note(_item_name(item))
	heading.name = "Item"
	heading.theme_type_variation = &"SectionLabel"
	heading.add_theme_color_override(&"font_color", StorytellerScreen.RARITY_COLORS[item["rarity"]])
	popup.add_content(heading)
	popup.add_content(_note(_stats_text(_rules.item_stats(key))))
	if _state.get_equipped().get(_rules.slot_of(item["model"])) != key:
		popup.add_button(tr("ui.conteur.equip"), true).pressed.connect(func() -> void:
			_rules.equip(_state, item["model"], item["rarity"], item["plus"], clock.call())
			_close_popup()
			_refresh()
			gear_changed.emit())
	popup.add_button(tr("ui.show.ok")).pressed.connect(_close_popup)
	if not Motion.is_reduced():
		Motion.pop_in(heading)
		if item["rarity"] != "common" or item["plus"] in _rules.milestone_levels():
			Motion.sparkle.call_deferred(heading)


func _fuse_all() -> void:
	var made := _rules.fuse_all(_state, clock.call())
	_refresh()
	if made == 0:
		return
	gear_changed.emit()
	var popup := _open_popup(tr("ui.atelier.done.fuse"))
	popup.add_content(_note(tr("ui.atelier.fused_count") % made))
	popup.add_button(tr("ui.show.ok"), true).pressed.connect(_close_popup)


func _open_popup(title: String) -> GamePopup:
	_close_popup()
	_popup = GamePopup.new()
	_popup.set_title(title)
	add_child(_popup)
	AudioDirector.of(self).attach_buttons.call_deferred(_popup)
	return _popup


func _close_popup() -> void:
	if _popup:
		remove_child(_popup)
		_popup.queue_free()
		_popup = null


## A card in the list; returns the column to fill.
func _card(key: String, heading: String, rarity: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.set_meta(&"key", key)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	card.add_child(row)
	var model := key.get_slice(":", 0)
	if _rules.models().has(model):
		var icon := ItemIcon.from_key(_rules.slot_of(model), key if key.contains(":") \
				else "%s:%s:0" % [model, rarity])
		icon.name = "Icon"
		row.add_child(icon)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 4)
	row.add_child(column)
	var label := _note(heading)
	label.name = "Name"
	label.theme_type_variation = &""
	if rarity != "common":
		label.text = "%s · %s" % [heading, tr("gear.rarity.%s" % rarity)]
		label.add_theme_color_override(&"font_color", StorytellerScreen.RARITY_COLORS[rarity])
	column.add_child(label)
	_list.add_child(card)
	return column


## "Étoffe 12 / 18", red when short.
func _add_cost(card: VBoxContainer, cost: Dictionary) -> void:
	for currency: String in cost:
		if cost[currency] <= 0:
			continue
		var line := CostLabel.new()
		line.centered = false
		line.add_theme_font_size_override(&"normal_font_size", 12)
		line.name = "Cost_" + currency
		line.show_cost("{%s} %s / %s" % [currency, NumberFormat.compact(_state.get_currency(currency)),
				NumberFormat.compact(cost[currency])], _state.get_currency(currency) < cost[currency])
		card.add_child(line)


## The action button, or the reason it is off and where to farm what is missing.
func _add_action(card: VBoxContainer, text: String, cost: Dictionary, action: Dictionary,
		button: Button = null) -> void:
	if button == null:
		button = _button(text)
	button.pressed.connect(_confirm.bind(action))
	card.add_child(button)
	for currency: String in cost:
		if _state.get_currency(currency) >= cost[currency]:
			continue
		button.disabled = true
		card.add_child(_reason(tr("ui.atelier.missing") % _currency_name(currency)))
		var source := Button.new()
		source.name = "Source"
		source.text = tr("ui.atelier.source.%s" % currency)
		source.custom_minimum_size = BUTTON_SIZE
		source.pressed.connect(func() -> void: source_requested.emit(currency))
		card.add_child(source)
		return


func _currency_name(currency: String) -> String:
	return tr("glossary.gold.title" if currency == "gold" else "gear.%s.name" % currency)


## "120 Or, 4 Étoffe"; the look is not an amount.
func _amounts(value: Dictionary) -> String:
	var texts := PackedStringArray()
	for currency: String in ["gold", "cloth", "mist_thread"]:
		if value.get(currency, 0) > 0:
			texts.append("%s %s" % [NumberFormat.compact(value[currency]), _currency_name(currency)])
	return ", ".join(texts)


func _item_name(item: Dictionary) -> String:
	return "%s +%d" % [tr("gear.%s.name" % item["model"]), item["plus"]]


func _stats_text(stats: Dictionary) -> String:
	var texts := PackedStringArray()
	for stat: String in stats:
		texts.append(StorytellerScreen.stat_text(stat, stats[stat]))
	return ", ".join(texts)


func _button(key: String) -> Button:
	var button := Button.new()
	button.name = "Action"
	button.text = tr(key)
	button.custom_minimum_size = BUTTON_SIZE
	return button


func _reason(text: String) -> Label:
	var label := _note(text)
	label.name = "Reason"
	label.add_theme_color_override(&"font_color", UiPalette.DANGER)
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
