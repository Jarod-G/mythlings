class_name RelicPanel
extends ProgressionPanel
## The relics screen of a monster (E7-6, #1010): its two relics around it, and under them what the
## picked socket can do. Empty: forge a relic of a chosen stat or wear a unique one (E13-8). Worn:
## raise it up to +10, change its stat, or swap it.

## The tallest the list of the picker gets, in px.
const PICKER_HEIGHT := 320.0
const COUNT_SECONDS := 0.4
const BUTTON_HEIGHT := 52.0
const CARD_SIZE := Vector2(0, 64)
const GAIN := Color("9be08a")
const PARCHMENT_GAIN := Color("265c42")

var _upgrades: Upgrades
var _uniques: UniqueRelics
var _slot := 0
var _stat := ""
## True while a worn relic is picking its new stat.
var _changing := false
var _text := ""
## The bonus now shown on the parchment, and the one it counts up from.
var _shown_bonus := 0.0

var _stage := RelicStage.new()
var _gold := CurrencyChip.new()
var _empty := VBoxContainer.new()
var _cards := GridContainer.new()
var _stat_buttons: Array[Button] = []
var _values: Array[Label] = []
var _worn := VBoxContainer.new()
var _title := Label.new()
var _picture := TextureRect.new()
var _sentence := Label.new()
var _steps := RelicSteps.new()
var _bonus_row := HBoxContainer.new()
var _bonus_icon := TextureRect.new()
var _now := Label.new()
var _next := Label.new()
var _full := Label.new()
var _forge_button := LongPressButton.new()
var _upgrade_button := LongPressButton.new()
var _row := HBoxContainer.new()
var _change_button := Button.new()
var _remove_button := Button.new()
var _swap_button := Button.new()
var _pick_button := Button.new()
var _pick_icon := TextureRect.new()
var _pick_detail := Label.new()
var _picker := ShopPopup.new()


func _ready() -> void:
	super()
	var background := StyleBoxFlat.new()
	background.bg_color = UiPalette.BACKGROUND
	add_theme_stylebox_override("panel", background)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	column.add_child(_stage)
	for i in PlayerState.RELIC_SLOTS:
		_stage.get_socket(i).pressed.connect(select_slot.bind(i))
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(ScreenTemplate.MARGIN))
	column.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", ScreenTemplate.SPACING)
	margin.add_child(body)
	_build_header()
	_build_empty(body)
	_build_worn(body)
	_build_pick()
	body.add_child(_pick_button)
	_build_buttons(body)
	_message.reparent(body, false)
	add_child(_picker)


func setup(loader: DataLoader) -> void:
	_upgrades = Upgrades.load_from(loader)
	_uniques = UniqueRelics.load_from(loader)


func select_slot(slot: int) -> void:
	_slot = slot
	_changing = false
	_stat = _stat_of(_current())
	_message.text = tr("ui.monster.hold")
	_refresh()


func select_stat(stat: String) -> void:
	_stat = stat
	_refresh()


## A worn relic shows the stats it can be forged again to.
func open_change() -> void:
	_changing = true
	for stat in Upgrades.RELIC_STATS:
		if stat != _stat_of(_current()):
			_stat = stat
			break
	_refresh()


## One step back inside the screen; false when the screen itself is to close.
func step_back() -> bool:
	if not _changing:
		return false
	select_slot(_slot)
	return true


## Forges the chosen stat: a new relic in an empty slot, otherwise the same relic re-forged.
func forge() -> void:
	var old := _bonus_text(_current())
	var errors: PackedStringArray
	if _current() == null:
		errors = _state.forge_relic(_definition.id, _slot, _stat, _upgrades, clock.call())
	else:
		errors = _state.reforge_relic(_definition.id, _slot, _stat, _upgrades, clock.call())
	if errors.is_empty():
		_changing = false
	_apply(errors)
	if errors.is_empty():
		progression_show().finished.connect(_stage.celebrate.bind(_slot), CONNECT_ONE_SHOT)
		progression_show().play_forge(_stat, _bonus_text(_current()), old)


func upgrade() -> void:
	var before := _shown_bonus
	var errors := _state.upgrade_relic(_definition.id, _slot, _upgrades, clock.call())
	_apply(errors)
	if not errors.is_empty() or Motion.is_reduced():
		return
	_stage.celebrate(_slot)
	var after := _shown_bonus
	_show_bonus(before)
	create_tween().tween_method(_show_bonus, before, after, COUNT_SECONDS)


## The owned unique relics, to wear one in the selected slot.
func open_picker() -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	var refused := false
	for id: String in _state.get_uniques():
		var button := Button.new()
		button.name = id
		var wearer := _wearer(id)
		button.text = "%s\n%s" % [tr("relic.%s.name" % id), tr("relic.%s.desc" % id)]
		if wearer != "":
			button.text += "\n" + tr("ui.monster.unique_worn") % tr("monster.%s.name" % wearer)
		button.custom_minimum_size = Vector2(0, 56)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 13)
		button.disabled = not _copy().equip_unique(_definition.id, _slot, id, _upgrades,
				clock.call()).is_empty()
		refused = refused or _other_slot_unique()
		button.pressed.connect(equip_unique.bind(id))
		list.add_child(button)
	var lines := PackedStringArray()
	var refund := _refund()
	if refused:
		lines.append(tr("ui.monster.unique_one"))
	elif refund > 0:
		lines.append(tr("ui.monster.unique_refund") % NumberFormat.compact(refund))
	# Six relics are taller than the screen: they scroll.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(PICKER_HEIGHT, list.get_child_count() * 72.0)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	_picker.open(tr("shop.unique_relics.name"), "\n".join(lines),
			[{"text": tr("ui.shop.cancel")}], scroll)


func equip_unique(id: String) -> void:
	_picker.close()
	_changing = false
	_apply(_state.equip_unique(_definition.id, _slot, id, _upgrades, clock.call()))


func remove_unique() -> void:
	_apply(_state.unequip_unique(_definition.id, _slot, clock.call()))


## Every text of the picked socket, one a line.
func get_relic_text() -> String:
	return _text


func get_gold_text() -> String:
	return _gold.get_amount_text()


func get_slot_button(slot: int) -> Button:
	return _stage.get_socket(slot)


func get_stat_button(stat: String) -> Button:
	return _stat_buttons[Upgrades.RELIC_STATS.find(stat)]


func get_forge_button() -> LongPressButton:
	return _forge_button


func get_upgrade_button() -> LongPressButton:
	return _upgrade_button


func get_change_button() -> Button:
	return _change_button


## "Relique unique" of an empty socket, or beside "Changer de stat".
func get_pick_button() -> Button:
	return _swap_button if _swap_button.visible else _pick_button


func get_remove_button() -> Button:
	return _remove_button


func get_picker() -> ShopPopup:
	return _picker


func _build_header() -> void:
	var header := VBoxContainer.new()
	header.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE,
			int(ScreenTemplate.MARGIN))
	_stage.add_child(header)
	_gold.size_flags_vertical = SIZE_SHRINK_CENTER
	ScreenTemplate.add_header(header, _name, _back_button, _gold)
	_name.add_theme_constant_override("outline_size", 6)
	_name.add_theme_color_override("font_outline_color", UiPalette.OUTLINE)
	_back_button.pressed.disconnect(hide)
	_back_button.pressed.connect(func() -> void:
		if not step_back():
			hide())


func _build_empty(body: VBoxContainer) -> void:
	_empty.add_theme_constant_override("separation", ScreenTemplate.SPACING)
	body.add_child(_empty)
	var question := Label.new()
	question.text = tr("ui.monster.relic_question")
	question.theme_type_variation = &"SectionLabel"
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.add_child(question)
	_cards.columns = 2
	_cards.add_theme_constant_override("h_separation", ScreenTemplate.SPACING)
	_cards.add_theme_constant_override("v_separation", ScreenTemplate.SPACING)
	_empty.add_child(_cards)
	var group := ButtonGroup.new()
	for stat in Upgrades.RELIC_STATS:
		var card := Button.new()
		card.toggle_mode = true
		card.button_group = group
		card.theme_type_variation = &"NavButton"
		card.custom_minimum_size = CARD_SIZE
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.pressed.connect(select_stat.bind(stat))
		var content := _fill(card)
		content.add_child(_icon(UiIcons.texture("stat_%s" % stat), 32))
		var lines := VBoxContainer.new()
		lines.size_flags_horizontal = SIZE_EXPAND_FILL
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		lines.add_theme_constant_override("separation", 0)
		content.add_child(lines)
		var head := HBoxContainer.new()
		lines.add_child(head)
		var name_label := Label.new()
		name_label.text = tr("ui.monster.stat_%s" % stat)
		head.add_child(name_label)
		var value := Label.new()
		value.add_theme_color_override("font_color", GAIN)
		head.add_child(value)
		var why := Label.new()
		why.text = tr("ui.monster.why_%s" % stat)
		why.theme_type_variation = &"SmallLabel"
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.add_theme_constant_override("line_spacing", -2)
		lines.add_child(why)
		_pass_taps(card)
		_cards.add_child(card)
		_stat_buttons.append(card)
		_values.append(value)


func _build_worn(body: VBoxContainer) -> void:
	var parchment := PanelContainer.new()
	parchment.theme_type_variation = &"Parchment"
	body.add_child(_worn)
	_worn.add_child(parchment)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", ScreenTemplate.SPACING)
	parchment.add_child(lines)
	_picture.custom_minimum_size = Vector2(64, 64)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lines.add_child(_picture)
	for label: Label in [_title, _sentence]:
		label.theme_type_variation = &"ParchmentLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(label)
	_title.add_theme_font_size_override("font_size", 20)
	lines.add_child(_steps)
	_bonus_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bonus_row.add_theme_constant_override("separation", ScreenTemplate.SPACING)
	lines.add_child(_bonus_row)
	_bonus_icon = _icon(null, 24)
	_bonus_row.add_child(_bonus_icon)
	for label: Label in [_now, _next]:
		label.theme_type_variation = &"ParchmentLabel"
		label.add_theme_font_size_override("font_size", 20)
		_bonus_row.add_child(label)
	_next.add_theme_color_override("font_color", PARCHMENT_GAIN)
	_full.theme_type_variation = &"ParchmentLabel"
	_full.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_full.add_theme_font_size_override("font_size", 13)
	lines.add_child(_full)


func _build_pick() -> void:
	_pick_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_pick_button.pressed.connect(open_picker)
	var content := _fill(_pick_button)
	_pick_icon = _icon(null, 32)
	content.add_child(_pick_icon)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	content.add_child(lines)
	var name_label := Label.new()
	name_label.text = tr("ui.monster.unique_pick")
	lines.add_child(name_label)
	_pick_detail.theme_type_variation = &"SmallLabel"
	lines.add_child(_pick_detail)
	_pass_taps(_pick_button)


func _build_buttons(body: VBoxContainer) -> void:
	for button: LongPressButton in [_forge_button, _upgrade_button]:
		button.theme_type_variation = &"PrimaryButton"
		button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
		body.add_child(button)
	_hold_to_confirm(_forge_button, forge)
	_hold_to_confirm(_upgrade_button, upgrade)
	_row.add_theme_constant_override("separation", ScreenTemplate.SPACING)
	body.add_child(_row)
	for button: Button in [_change_button, _remove_button, _swap_button]:
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 13)
		_row.add_child(button)
	_change_button.pressed.connect(open_change)
	_remove_button.text = tr("ui.monster.unique_remove")
	_remove_button.pressed.connect(remove_unique)
	_swap_button.pressed.connect(open_picker)


## The content of a button made of several labels.
func _fill(button: Button) -> HBoxContainer:
	var content := HBoxContainer.new()
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	content.add_theme_constant_override("separation", ScreenTemplate.SPACING)
	button.add_child(content)
	return content


## The content of a button lets the taps through.
static func _pass_taps(button: Button) -> void:
	for control: Control in button.find_children("*", "Control", true, false):
		control.mouse_filter = MOUSE_FILTER_IGNORE


func _icon(texture: Texture2D, side: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	return icon


## The gold the forged relic of the selected slot gives back when a unique takes its place.
func _refund() -> int:
	var relic: Variant = _current()
	var uniques := _state.get_uniques()
	if relic == null or not relic.has("stat") or uniques.is_empty():
		return 0
	var trial := _copy()
	if not trial.equip_unique(_definition.id, _slot, uniques[0], _upgrades, clock.call()).is_empty():
		return 0
	return trial.get_currency("gold") - _state.get_currency("gold")


func _other_slot_unique() -> bool:
	var relics: Array = _state.get_monster(_definition.id)["relics"]
	for i in relics.size():
		if i != _slot and relics[i] != null and relics[i].has("unique"):
			return true
	return false


## The monster wearing `id`, "" none.
func _wearer(id: String) -> String:
	for monster_id in _state.get_monster_ids():
		for relic: Variant in _state.get_monster(monster_id)["relics"]:
			if relic != null and relic.get("unique") == id:
				return monster_id
	return ""


## The stat the choices start on: the forged relic's, else the first one.
func _stat_of(relic: Variant) -> String:
	return relic["stat"] if relic != null and relic.has("stat") else Upgrades.RELIC_STATS[0]


## "ATQ +12 %" for a stat at `plus`.
func _stat_text(stat: String, plus: int) -> String:
	return tr("ui.show.relic_bonus") % [tr("ui.monster.stat_%s" % stat),
			NumberFormat.percent(_upgrades.relic_bonus(stat, plus))]


## "ATQ +12 %" for a relic, "" for an empty slot.
func _bonus_text(relic: Variant) -> String:
	return "" if relic == null else _stat_text(relic["stat"], relic["plus"])


func _reset() -> void:
	_slot = 0
	_changing = false
	_stat = _stat_of(_current())


## The relic of the selected slot, null when empty.
func _current() -> Variant:
	return _state.get_monster(_definition.id)["relics"][_slot]


func _show_bonus(bonus: float) -> void:
	_shown_bonus = bonus
	_now.text = "+%s %%" % NumberFormat.percent(bonus)


func _refresh() -> void:
	_name.text = tr("ui.monster.relics")
	if _message.text == "":
		_message.text = tr("ui.monster.hold")
	_gold.show_amount("gold", _state.get_currency("gold"))
	_stage.show_monster(_definition.id, _definition.element)
	var relics: Array = _state.get_monster(_definition.id)["relics"]
	for i in relics.size():
		_show_socket(i, relics[i])
		_stage.get_socket(i).set_pressed_no_signal(i == _slot)
	var relic: Variant = _current()
	var unique: bool = relic != null and relic.has("unique")
	var choosing: bool = relic == null or _changing
	_empty.visible = choosing
	_worn.visible = not choosing
	_pick_button.visible = relic == null
	_forge_button.visible = choosing
	_upgrade_button.visible = not choosing and not unique
	_row.visible = not choosing
	_change_button.visible = not unique
	_remove_button.visible = unique
	_swap_button.visible = not choosing
	_swap_button.text = tr("ui.monster.relic_change" if unique else "ui.monster.unique_pick")
	_swap_button.disabled = _state.get_uniques().is_empty()
	_show_pick()
	if choosing:
		_show_choices(relic)
	else:
		_show_worn(relic)


func _show_socket(slot: int, relic: Variant) -> void:
	if relic == null:
		_stage.show_socket(slot, null, tr("ui.monster.socket_empty"))
	elif relic.has("unique"):
		_stage.show_socket(slot, load(UniqueShopScreen.ICON % relic["unique"]),
				tr("relic.%s.name" % relic["unique"]))
	else:
		_stage.show_socket(slot, UiIcons.texture("stat_%s" % relic["stat"]),
				tr("ui.monster.relic") % [tr("ui.monster.stat_%s" % relic["stat"]), relic["plus"]])


func _show_pick() -> void:
	var uniques := _state.get_uniques()
	var free := uniques.filter(func(id: String) -> bool: return _wearer(id) == "")
	_pick_button.disabled = uniques.is_empty()
	_pick_icon.texture = null if uniques.is_empty() \
			else load(UniqueShopScreen.ICON % (uniques if free.is_empty() else free)[0])
	if uniques.is_empty():
		_pick_detail.text = tr("ui.monster.unique_none")
	elif free.is_empty():
		_pick_detail.text = tr("ui.monster.unique_elsewhere")
	else:
		_pick_detail.text = tr("ui.monster.unique_bag") % free.size()


## The four stats and the price of forging the picked one.
func _show_choices(relic: Variant) -> void:
	var plus: int = 0 if relic == null else relic.get("plus", 0)
	var lines := PackedStringArray([tr("ui.monster.relic_question")])
	for i in Upgrades.RELIC_STATS.size():
		var stat: String = Upgrades.RELIC_STATS[i]
		_values[i].text = "+%s %%" % NumberFormat.percent(_upgrades.relic_bonus(stat, plus))
		_stat_buttons[i].set_pressed_no_signal(stat == _stat)
		_stat_buttons[i].disabled = relic != null and relic.get("stat") == stat
	_text = "\n".join(lines)
	var key := "ui.monster.forge" if relic == null else "ui.monster.reforge"
	var trial := _copy()
	var refused := trial.forge_relic(_definition.id, _slot, _stat, _upgrades, clock.call()) \
			if relic == null \
			else trial.reforge_relic(_definition.id, _slot, _stat, _upgrades, clock.call())
	_price(_forge_button, key, _upgrades.forge_gold(), not refused.is_empty())


func _show_worn(relic: Dictionary) -> void:
	var unique := relic.has("unique")
	_picture.visible = unique
	_sentence.visible = unique
	_steps.visible = not unique
	_bonus_row.visible = not unique
	_full.visible = not unique
	if unique:
		_picture.texture = load(UniqueShopScreen.ICON % relic["unique"])
		_title.text = tr("relic.%s.name" % relic["unique"])
		_sentence.text = tr("relic.%s.desc" % relic["unique"])
		_text = "%s\n%s" % [_title.text, _sentence.text]
		return
	var stat: String = relic["stat"]
	var plus: int = relic["plus"]
	var max_plus := PlayerState.RELIC_PLUS_MAX
	var full := plus >= max_plus
	_title.text = tr("ui.monster.relic_title_%s" % stat) % plus
	_steps.show_plus(plus)
	_bonus_icon.texture = UiIcons.texture("stat_%s" % stat)
	_show_bonus(_upgrades.relic_bonus(stat, plus))
	_next.visible = not full
	if not full:
		_next.text = "› +%s %%" % NumberFormat.percent(_upgrades.relic_bonus(stat, plus + 1))
	_full.text = tr("ui.monster.upgrade_max") if full \
			else tr("ui.monster.relic_at_max") % [max_plus, _stat_text(stat, max_plus)]
	var shown := PackedStringArray([_title.text, _now.text])
	if not full:
		shown.append(_next.text)
	shown.append(_full.text)
	_text = "\n".join(shown)
	_change_button.text = tr("ui.monster.relic_change_stat") \
			% NumberFormat.compact(_upgrades.forge_gold())
	_change_button.icon = UiIcons.texture("currency_gold")
	if full:
		_upgrade_button.text = tr("ui.monster.upgrade_max")
		_upgrade_button.icon = null
		_upgrade_button.disabled = true
		_upgrade_button.remove_theme_color_override("font_disabled_color")
	else:
		var refused := _copy().upgrade_relic(_definition.id, _slot, _upgrades, clock.call())
		_price(_upgrade_button, "ui.monster.upgrade", _upgrades.upgrade_gold(plus),
				not refused.is_empty())


## A honey button with its price, in red when the gold is missing.
func _price(button: LongPressButton, key: String, cost: int, refused: bool) -> void:
	button.text = tr(key) % NumberFormat.compact(cost)
	button.icon = UiIcons.texture("currency_gold")
	button.disabled = refused
	if _state.get_currency("gold") < cost:
		button.add_theme_color_override("font_disabled_color", UiPalette.DANGER.lightened(0.3))
	else:
		button.remove_theme_color_override("font_disabled_color")
