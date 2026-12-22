class_name AtelierScreen
extends Control
## The Atelier (E16-10, #701): the forge banner, the materials, four tabs, a slot filter and the
## rows; a tap picks a row and the one button at the bottom names what it does. The collection book
## opens from the header. Display only: every rule and number comes from StorytellerGear; an action
## is previewed before it is confirmed.

signal closed
## The player wants to farm `currency`.
signal source_requested(currency: String)
## The gear changed.
signal gear_changed

const TABS: Array[String] = ["craft", "fuse", "forge", "recycle", "collection"]
const BUTTON_SIZE := Vector2(96, 48)
const ALL := "all"
const BANNER := "res://assets/sprites/ambiance/forge.png"
## Room left under the header for the hearth.
const HEARTH_GAP := 32
const ROW_HEIGHT := 72
const TITLE_SIZE := 28

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _state: PlayerState
var _rules: StorytellerGear
var _power: TeamPower
var _tabs := FilterChips.new()
var _chips := {}  # currency -> CurrencyChip
var _list := VBoxContainer.new()
var _slots := FilterChips.new()
var _action := Button.new()
var _reason_line := Label.new()
var _scroll := ScrollContainer.new()
var _picked := ""  # key of the picked row
var _actions := {}  # key -> {action, why, cost, verb}
var _frames := {}  # key -> StyleBoxFlat of the row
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
	add_child(ScreenBanner.new(BANNER, -34.0,
			[{"at": Vector2(90, 62), "radius": 32, "color": Color("f77622")}]))
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(ScreenTemplate.MARGIN))
	column.add_theme_constant_override(&"separation", 8)
	add_child(column)
	var title := Label.new()
	title.text = tr("ui.atelier.title")
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	var gap := Control.new()
	gap.custom_minimum_size.y = HEARTH_GAP
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(gap)
	var owned := HBoxContainer.new()
	owned.alignment = BoxContainer.ALIGNMENT_CENTER
	owned.add_theme_constant_override(&"separation", 8)
	column.add_child(owned)
	for currency: String in ["gold", "cloth", "mist_thread"]:
		var chip := CurrencyChip.new()
		chip.set_named(true)
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		owned.add_child(chip)
		_chips[currency] = chip
	column.add_child(_tabs)
	for tab in TABS:
		_tabs.add_chip(tab, tr("ui.atelier.tab.%s" % tab))
	# Four tabs share the width.
	for tab in TABS:
		var chip := _tabs.get_chip(tab)
		chip.add_theme_font_size_override(&"font_size", 13)
	# The collection is not a fifth tab: the header button opens it.
	_tabs.get_chip("collection").hide()
	_tabs.chosen.connect(func(_id: String) -> void: _refresh())
	column.add_child(_slots)
	_slots.add_chip(ALL, tr("ui.atelier.all"))
	for slot: String in PlayerState.GEAR_SLOTS:
		_slots.add_chip(slot, tr("ui.atelier.slot.%s" % slot))
	_slots.chosen.connect(func(_id: String) -> void: _refresh())
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 6)
	_scroll.add_child(_list)
	_reason_line.theme_type_variation = &"SmallLabel"
	_reason_line.name = "Reason"
	_reason_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason_line.add_theme_color_override(&"font_color", UiPalette.DANGER.lightened(0.3))
	column.add_child(_reason_line)
	_action.custom_minimum_size = BUTTON_SIZE
	_action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_action.pressed.connect(_act)
	column.add_child(_action)
	var back := Button.new()
	back.pressed.connect(func() -> void:
		hide()
		closed.emit())
	var book := Button.new()
	book.name = "Book"
	book.custom_minimum_size = Vector2(48, 48)
	book.icon = UiIcons.texture("nav_grimoire", 24)
	book.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	book.tooltip_text = tr("ui.atelier.tab.collection")
	book.accessibility_name = tr("ui.atelier.tab.collection")
	book.pressed.connect(func() -> void:
		open_tab("craft" if _tabs.get_selected() == "collection" else "collection"))
	ScreenTemplate.add_header(column, title, back, book)


func open(state: PlayerState, tab := "craft") -> void:
	_state = state
	_close_popup()
	show()
	open_tab(tab)


func open_tab(tab: String) -> void:
	_tabs.select(tab)
	_refresh()


## The row of `key` becomes the one the bottom button acts on.
func pick(key: String) -> void:
	if not _actions.has(key):
		return
	_picked = key
	_paint_picked()


func get_picked() -> String:
	return _picked


func get_slot_filter() -> FilterChips:
	return _slots


func get_action_button() -> Button:
	return _action


## Why the bottom button cannot act on the picked row, "" when it can.
func get_reason_text() -> String:
	return _reason_line.text if _reason_line.visible else ""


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
	_actions.clear()
	_frames.clear()
	_slots.visible = _tabs.get_selected() != "collection"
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
	if not _actions.has(_picked):
		_picked = "" if _actions.is_empty() else str(_actions.keys()[0])
	_paint_picked()
	AudioDirector.of(self).attach_buttons.call_deferred(self)


func _show_craft() -> void:
	for slot: String in PlayerState.GEAR_SLOTS:
		for model: String in _rules.models():
			if _rules.slot_of(model) != slot or not _wanted(model):
				continue
			var recipe := _rules.recipe(model)
			var card := _card(model, tr("gear.%s.name" % model), "common")
			card.add_child(_note(_stats_text(_rules.item_stats(
					PlayerState.gear_key(model, "common", 0)))))
			_add_cost(card, recipe)
			_offer(model, "craft", model, {"action": "craft", "model": model}, recipe)


func _show_fuse() -> void:
	var stacks := {}  # "model:rarity" -> {model, rarity}
	var possible := 0
	for item: Dictionary in _state.get_gear():
		if _rules.next_rarity(item["rarity"]) != "":
			stacks["%s:%s" % [item["model"], item["rarity"]]] = item
	for key: String in stacks:
		var model: String = stacks[key]["model"]
		var rarity: String = stacks[key]["rarity"]
		var owned := _available(_state, model, rarity)
		var needed := _rules.fusion_count(rarity)
		if owned >= needed:
			possible += 1
		if not _wanted(model):
			continue
		var card := _card(key, tr("gear.%s.name" % model), rarity)
		var into := tr("gear.rarity.%s" % _rules.next_rarity(rarity))
		card.add_child(_note(tr("ui.atelier.fusion_line") % [owned, needed, into]))
		_offer(key, "fuse", model, {"action": "fuse", "model": model, "rarity": rarity}, {},
				tr("ui.atelier.need_copies") % (needed - owned) if owned < needed else "")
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
		if not _wanted(item["model"]):
			continue
		var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
		var next: int = item["plus"] + 1
		var card := _card(key, _item_name(item), item["rarity"])
		card.add_child(_note(_stats_text(_rules.item_stats(key))))
		var cost := _rules.forge_cost(next)
		var ahead := milestones.filter(func(level: int) -> bool: return level >= next)
		if not cost.is_empty() and not ahead.is_empty():
			var names := ahead.map(func(level: int) -> String: return "+%d" % level)
			card.add_child(_note(tr("ui.atelier.milestones") % ", ".join(names)))
		_add_cost(card, cost)
		_offer(key, "forge", item["model"], {"action": "forge", "model": item["model"],
				"rarity": item["rarity"], "plus": item["plus"]}, cost,
				tr("ui.atelier.forge_max") if cost.is_empty() else "")
	if _list.get_child_count() == 0:
		_list.add_child(_note(tr("ui.atelier.empty")))


func _show_recycle() -> void:
	for item: Dictionary in _state.get_gear():
		if not _wanted(item["model"]):
			continue
		var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
		var card := _card(key, "%s ×%d" % [_item_name(item), item["count"]], item["rarity"])
		card.add_child(_note(tr("ui.atelier.gives") % _amounts(
				_rules.recycle_value(item["rarity"], item["plus"]))))
		var worn := _state.get_gear_available(item["model"], item["rarity"], item["plus"]) == 0
		_offer(key, "recycle", item["model"], {"action": "recycle", "model": item["model"],
				"rarity": item["rarity"], "plus": item["plus"]}, {},
				tr("ui.atelier.worn") if worn else "")
	if _list.get_child_count() == 0:
		_list.add_child(_note(tr("ui.atelier.empty")))


func _wanted(model: String) -> bool:
	return _slots.get_selected() in [ALL, _rules.slot_of(model)]


## What the bottom button does once the row `key` is picked. `why` forbids it; a `cost` not held
## turns the button into the way to what is missing.
func _offer(key: String, verb: String, model: String, action: Dictionary, cost: Dictionary,
		why := "") -> void:
	var missing := ""
	for currency: String in cost:
		if why == "" and _state.get_currency(currency) < cost[currency]:
			missing = currency
			why = tr("ui.atelier.missing") % _currency_name(currency)
			break
	var named := tr("ui.atelier.the.%s" % _rules.slot_of(model)) % tr("gear.%s.name" % model)
	_actions[key] = {"action": action, "why": why, "source": missing,
			"text": tr("ui.atelier.do.%s" % verb) % named}


func _paint_picked() -> void:
	for key: String in _frames:
		_frames[key].border_color = UiPalette.PRIMARY if key == _picked else UiPalette.PANEL_LIGHT
	var offered: Dictionary = _actions.get(_picked, {})
	_action.visible = not offered.is_empty()
	_reason_line.visible = offered.get("why", "") != ""
	if offered.is_empty():
		return
	_reason_line.text = offered["why"]
	var source: String = offered["source"]
	_action.theme_type_variation = &"PrimaryButton" if source == "" else &""
	_action.text = offered["text"] if source == "" else tr("ui.atelier.source.%s" % source)
	_action.disabled = source == "" and offered["why"] != ""


func _act() -> void:
	var offered: Dictionary = _actions[_picked]
	if offered["source"] != "":
		source_requested.emit(offered["source"])
	else:
		_confirm(offered["action"])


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


## A row of the list, picked by a tap; returns the column to fill.
func _card(key: String, heading: String, rarity: String) -> VBoxContainer:
	var card := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = UiPalette.PANEL
	frame.border_color = UiPalette.PANEL_LIGHT
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(12)
	frame.set_content_margin_all(8)
	card.add_theme_stylebox_override(&"panel", frame)
	card.custom_minimum_size.y = ROW_HEIGHT
	card.mouse_filter = MOUSE_FILTER_PASS
	card.set_meta(&"key", key)
	if _tabs.get_selected() != "collection":
		_frames[key] = frame
		var tap := IconTap.guard(card)
		card.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT and tap.call():
				pick(key))
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 8)
	card.add_child(row)
	var model := key.get_slice(":", 0)
	if _rules.models().has(model):
		var icon := ItemIcon.from_key(_rules.slot_of(model), key if key.contains(":") \
				else "%s:%s:0" % [model, rarity])
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(56, 56)
		row.add_child(icon)
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 2)
	row.add_child(column)
	var label := _note(heading)
	label.name = "Name"
	label.theme_type_variation = &""
	if rarity != "common":
		label.text = "%s · %s" % [heading, tr("gear.rarity.%s" % rarity)]
		label.add_theme_color_override(&"font_color", StorytellerScreen.RARITY_COLORS[rarity])
	# Every line of a row reads from the left.
	column.child_entered_tree.connect(func(child: Node) -> void:
		if child is Label:
			(child as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT)
	column.add_child(label)
	_list.add_child(card)
	return column


## The amounts of a recipe on one line, those not held in red.
func _add_cost(card: VBoxContainer, cost: Dictionary) -> void:
	var parts := PackedStringArray()
	for currency: String in cost:
		if cost[currency] <= 0:
			continue
		var part := "{%s} %s" % [currency, NumberFormat.compact(cost[currency])]
		parts.append(CostLabel.danger(part, _state.get_currency(currency) < cost[currency]))
	if parts.is_empty():
		return
	var line := CostLabel.new()
	line.centered = false
	line.name = "Cost"
	line.add_theme_font_size_override(&"normal_font_size", 13)
	line.show_cost("   ".join(parts))
	card.add_child(line)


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


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label
