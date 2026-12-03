class_name TalentPanel
extends ProgressionPanel
## The three talent tiers of a monster (E7-6): one talent out of three per tier, held to choose.
## Choosing another one later pays the tier again.

const OPTION_HEIGHT := 80

var _talents: Talents
var _tier := 1
var _tier_buttons: Array[Button] = []
## The "!" of each tier tab: the free slot, when one of its talents can be paid (E10-62).
var _tier_badges: Array[Badge] = []
var _option_buttons: Array[LongPressButton] = []
var _option_ids: PackedStringArray = []

@onready var _tiers: HBoxContainer = %Tiers
@onready var _cost: CostLabel = CostLabel.replace(%Cost)
@onready var _options: VBoxContainer = %Options


func _ready() -> void:
	super()
	var names := range(PlayerState.TALENT_TIERS).map(
			func(i: int) -> String: return tr("ui.monster.tier") % (i + 1))
	_tier_buttons = make_choices(_tiers, names, func(i: int) -> void: select_tier(i + 1))
	for button in _tier_buttons:
		_tier_badges.append(Badge.attach_alert(button))


func setup(loader: DataLoader) -> void:
	_talents = Talents.load_from(loader)


## `tier` from 1.
func select_tier(tier: int) -> void:
	_tier = tier
	_refresh()


func choose(talent_id: String) -> void:
	if talent_id == _chosen():
		_message.text = tr("ui.monster.already")
		return
	_apply(_state.choose_talent(_definition, _tier, talent_id, _talents, clock.call()))


func get_tier() -> int:
	return _tier


func get_cost_text() -> String:
	return _cost.get_plain()


## True when the tab of `tier` shows a "!": it is the free slot and a talent of it can be paid.
func has_tier_badge(tier: int) -> bool:
	return _tier_badges[tier - 1].visible


## True when the button of `talent_id` shows a "!": the slot is free and it can be paid.
func has_option_badge(talent_id: String) -> bool:
	var button := get_option_button(talent_id)
	return button.get_children().any(func(child: Node) -> bool: return child is Badge and child.visible)


func get_tier_button(tier: int) -> Button:
	return _tier_buttons[tier - 1]


func get_option_ids() -> PackedStringArray:
	return _option_ids


func get_option_button(talent_id: String) -> LongPressButton:
	return _option_buttons[_option_ids.find(talent_id)]


## Opens on the first tier without a talent.
func _reset() -> void:
	var chosen: Array = _state.get_monster(_definition.id)["talents"]
	_tier = maxi(chosen.find(null), 0) + 1


## The talent chosen at the selected tier, "" if none.
func _chosen() -> String:
	var talent: Variant = _state.get_monster(_definition.id)["talents"][_tier - 1]
	return "" if talent == null else talent


func _refresh() -> void:
	mark_choice(_tier_buttons, _tier - 1)
	var cost := _talents.tier_cost(_tier)
	_cost.show_cost("%s\n%s" % [tr("ui.monster.tier_level") % cost["min_level"],
			_essence_line(cost["essences"])])
	for button in _option_buttons:
		_options.remove_child(button)
		button.queue_free()
	_option_buttons.clear()
	_option_ids = _talents.options(_definition.role, _tier)
	var chosen := _chosen()
	for id in _option_ids:
		var button := _make_option(id, id == chosen)
		_options.add_child(button)
		_option_buttons.append(button)
		# The free slot: the talent that can be paid carries the "!" down to the button to hold.
		if chosen == "" and not button.disabled:
			Badge.attach_alert(button).show()
	var free: int = _state.get_monster(_definition.id)["talents"].find(null) + 1
	for i in _tier_badges.size():
		_tier_badges[i].visible = i + 1 == free and Array(_talents.options(_definition.role, i + 1)).any(
				func(id: String) -> bool: return _copy().choose_talent(_definition, i + 1, id,
						_talents, clock.call()).is_empty())


func _make_option(id: String, chosen: bool) -> LongPressButton:
	var button := LongPressButton.new()
	var row := _talents.talent(id)
	var effect: String = row["effect"]
	var title := tr("talent.%s.name" % effect)
	var value := _value_text(effect, row["value"])
	if value != "":
		title += " " + value
	if chosen:
		title += " · " + tr("ui.monster.chosen")
	button.text = "%s\n%s" % [title, tr("talent.%s.description" % effect)]
	button.custom_minimum_size = Vector2(0, OPTION_HEIGHT)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if chosen:
		button.theme_type_variation = &"PrimaryButton"
	else:
		button.disabled = not _copy().choose_talent(_definition, _tier, id, _talents,
				clock.call()).is_empty()
	_hold_to_confirm(button, choose.bind(id))
	return button


## How a talent's value reads: energy points, a share in percent, nothing for a yes-or-no effect.
func _value_text(effect: String, value: float) -> String:
	if effect in Talents.FLAGS:
		return ""
	if effect == Lineages.START_ENERGY:
		return "+%d" % roundi(value)
	var share := tr("ui.monster.percent") % NumberFormat.percent(value)
	return ("-" if effect == Lineages.FIRST_ULTIMATE_DISCOUNT else "+") + share
