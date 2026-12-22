class_name RelicPanel
extends ProgressionPanel
## The two relic slots of a monster (E7-6): forge a relic of a chosen stat, forge it again to
## another stat, or raise it up to +10; or wear an owned unique relic (E13-8).

var _upgrades: Upgrades
var _slot := 0
var _stat := ""
var _slot_buttons: Array[Button] = []
var _stat_buttons: Array[Button] = []
var _uniques: UniqueRelics
var _pick_button := Button.new()
var _remove_button := Button.new()
var _picker := ShopPopup.new()
## The tallest the list of the picker gets, in px.
const PICKER_HEIGHT := 320.0

@onready var _slots: HBoxContainer = %Slots
@onready var _stats: HBoxContainer = %Stats
@onready var _relic: Label = %Relic
@onready var _gold: CostLabel = CostLabel.replace(%Gold)
@onready var _forge_button: LongPressButton = %ForgeButton
@onready var _upgrade_button: LongPressButton = %UpgradeButton


func _ready() -> void:
	super()
	var slot_names := range(PlayerState.RELIC_SLOTS).map(
			func(i: int) -> String: return tr("ui.monster.slot") % (i + 1))
	_slot_buttons = make_choices(_slots, slot_names, select_slot)
	var stat_names := Upgrades.RELIC_STATS.map(
			func(stat: String) -> String: return tr("ui.monster.stat_%s" % stat))
	_stat_buttons = make_choices(_stats, stat_names,
			func(i: int) -> void: select_stat(Upgrades.RELIC_STATS[i]))
	for i in _stat_buttons.size():
		_stat_buttons[i].icon = UiIcons.texture("stat_%s" % Upgrades.RELIC_STATS[i])
	_hold_to_confirm(_forge_button, forge)
	_hold_to_confirm(_upgrade_button, upgrade)
	var layout := _stats.get_parent()
	for button: Button in [_pick_button, _remove_button]:
		button.custom_minimum_size = Vector2(200, 48)
		button.size_flags_horizontal = SIZE_SHRINK_CENTER
		layout.add_child(button)
		layout.move_child(button, _stats.get_index() + 1)
	_pick_button.text = tr("ui.monster.unique_pick")
	_pick_button.pressed.connect(open_picker)
	_remove_button.text = tr("ui.monster.unique_remove")
	_remove_button.pressed.connect(remove_unique)
	add_child(_picker)


func setup(loader: DataLoader) -> void:
	_upgrades = Upgrades.load_from(loader)
	_uniques = UniqueRelics.load_from(loader)


func select_slot(slot: int) -> void:
	_slot = slot
	var relic: Variant = _current()
	_stat = _stat_of(relic)
	_refresh()


func select_stat(stat: String) -> void:
	_stat = stat
	_refresh()


## Forges the chosen stat: a new relic in an empty slot, otherwise the same relic re-forged.
func forge() -> void:
	var old := _bonus_text(_current())
	var errors: PackedStringArray
	if _current() == null:
		errors = _state.forge_relic(_definition.id, _slot, _stat, _upgrades, clock.call())
	else:
		errors = _state.reforge_relic(_definition.id, _slot, _stat, _upgrades, clock.call())
	_apply(errors)
	if errors.is_empty():
		progression_show().play_forge(_stat, _bonus_text(_current()), old)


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
	_apply(_state.equip_unique(_definition.id, _slot, id, _upgrades, clock.call()))


func remove_unique() -> void:
	_apply(_state.unequip_unique(_definition.id, _slot, clock.call()))


func get_pick_button() -> Button:
	return _pick_button


func get_remove_button() -> Button:
	return _remove_button


func get_picker() -> ShopPopup:
	return _picker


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


## "ATQ +12 %" for a relic, "" for an empty slot.
func _bonus_text(relic: Variant) -> String:
	if relic == null:
		return ""
	return tr("ui.show.relic_bonus") % [tr("ui.monster.stat_%s" % relic["stat"]),
			NumberFormat.percent(_upgrades.relic_bonus(relic["stat"], relic["plus"]))]


func upgrade() -> void:
	_apply(_state.upgrade_relic(_definition.id, _slot, _upgrades, clock.call()))


func get_relic_text() -> String:
	return _relic.text


func get_gold_text() -> String:
	return _gold.get_plain()


func get_slot_button(slot: int) -> Button:
	return _slot_buttons[slot]


func get_stat_button(stat: String) -> Button:
	return _stat_buttons[Upgrades.RELIC_STATS.find(stat)]


func get_forge_button() -> LongPressButton:
	return _forge_button


func get_upgrade_button() -> LongPressButton:
	return _upgrade_button


func _reset() -> void:
	_slot = 0
	var relic: Variant = _current()
	_stat = _stat_of(relic)


## The relic of the selected slot, null when empty.
func _current() -> Variant:
	return _state.get_monster(_definition.id)["relics"][_slot]


func _refresh() -> void:
	var relic: Variant = _current()
	mark_choice(_slot_buttons, _slot)
	mark_choice(_stat_buttons, Upgrades.RELIC_STATS.find(_stat))
	_gold.show_cost(tr("ui.monster.gold_have") % NumberFormat.compact(_state.get_currency("gold")))
	var id := _definition.id
	var forge_key := "ui.monster.forge" if relic == null else "ui.monster.reforge"
	_forge_button.text = tr(forge_key) % NumberFormat.compact(_upgrades.forge_gold())
	_forge_button.icon = UiIcons.texture("currency_gold")
	var trial := _copy()
	var refused := trial.forge_relic(id, _slot, _stat, _upgrades, clock.call()) if relic == null \
			else trial.reforge_relic(id, _slot, _stat, _upgrades, clock.call())
	_forge_button.disabled = not refused.is_empty()
	var unique: bool = relic != null and relic.has("unique")
	_pick_button.visible = not _state.get_uniques().is_empty()
	_remove_button.visible = unique
	for control: Control in [_stats, _forge_button, _upgrade_button]:
		control.visible = not unique
	if unique:
		_relic.text = "%s\n%s" % [tr("relic.%s.name" % relic["unique"]),
				tr("relic.%s.desc" % relic["unique"])]
		return
	_upgrade_button.disabled = not _copy().upgrade_relic(id, _slot, _upgrades,
			clock.call()).is_empty()
	if relic == null:
		_relic.text = tr("ui.monster.slot_empty")
		_upgrade_button.text = tr("ui.monster.upgrade_none")
		_upgrade_button.icon = null
		return
	var stat: String = relic["stat"]
	var plus: int = relic["plus"]
	var title := tr("ui.monster.relic") % [tr("ui.monster.stat_%s" % stat), plus]
	var bonus := NumberFormat.percent(_upgrades.relic_bonus(stat, plus))
	if plus >= PlayerState.RELIC_PLUS_MAX:
		_relic.text = "%s\n%s" % [title, tr("ui.monster.bonus") % bonus]
		_upgrade_button.text = tr("ui.monster.upgrade_max")
		_upgrade_button.icon = null
	else:
		var next := NumberFormat.percent(_upgrades.relic_bonus(stat, plus + 1))
		_relic.text = "%s\n%s" % [title, tr("ui.monster.bonus_next") % [bonus, next]]
		_upgrade_button.text = tr("ui.monster.upgrade") \
				% NumberFormat.compact(_upgrades.upgrade_gold(plus))
		_upgrade_button.icon = UiIcons.texture("currency_gold")
