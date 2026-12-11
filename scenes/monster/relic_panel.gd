class_name RelicPanel
extends ProgressionPanel
## The two relic slots of a monster (E7-6): forge a relic of a chosen stat, forge it again to
## another stat, or raise it up to +10.

var _upgrades: Upgrades
var _slot := 0
var _stat := ""
var _slot_buttons: Array[Button] = []
var _stat_buttons: Array[Button] = []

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


func setup(loader: DataLoader) -> void:
	_upgrades = Upgrades.load_from(loader)


func select_slot(slot: int) -> void:
	_slot = slot
	var relic: Variant = _current()
	_stat = Upgrades.RELIC_STATS[0] if relic == null else relic["stat"]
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
	_stat = Upgrades.RELIC_STATS[0] if relic == null else relic["stat"]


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
