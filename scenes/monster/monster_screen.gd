class_name MonsterScreen
extends PanelContainer
## Progression of one owned monster (E7-4): level and awakening, each showing what the player has
## against what it costs, confirmed by a long press (GDD §8: irreversible actions). The core
## decides: whether an action is possible is asked to it on a copy of the state.

## The state changed through this screen.
signal upgraded

const LEVEL_GROWTH_ID := "stat_growth_per_level"
const STATS: Array[String] = ["hp", "atk", "def", "spd"]
## Weeks since launch for the weekly level cap, until the server config gives it (E6-4).
const WEEKS_SINCE_LAUNCH := 0

## Current Unix time in seconds, given by the owner (the state records when it changed).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _leveling: Leveling
var _upgrades: Upgrades
var _talents: Talents
var _level_growth := 0.0
var _definition: MonsterDef
var _state: PlayerState

@onready var _name: Label = %Name
@onready var _portrait: MonsterPortrait = %Portrait
@onready var _stats: Label = %Stats
@onready var _level: Label = %Level
@onready var _level_cost: Label = %LevelCost
@onready var _stars: Label = %Stars
@onready var _stars_cost: Label = %StarsCost
@onready var _message: Label = %Message
@onready var _back_button: Button = %BackButton
@onready var _awaken_button: LongPressButton = %AwakenButton
@onready var _level_button: LongPressButton = %LevelButton


func _ready() -> void:
	_back_button.text = tr("ui.monster.back")
	_back_button.pressed.connect(hide)
	_awaken_button.text = tr("ui.monster.awaken")
	_level_button.text = tr("ui.monster.level_up")
	_level_button.long_pressed.connect(level_up)
	_awaken_button.long_pressed.connect(awaken)
	for button: LongPressButton in [_level_button, _awaken_button]:
		button.tapped.connect(func() -> void: _message.text = tr("ui.monster.hold"))


func setup(loader: DataLoader) -> void:
	_leveling = Leveling.load_from(loader)
	_upgrades = Upgrades.load_from(loader)
	_talents = Talents.load_from(loader)
	_level_growth = loader.load_table("balance")[LEVEL_GROWTH_ID]["value"]


## Shows the screen for a monster `state` owns.
func show_monster(definition: MonsterDef, state: PlayerState) -> void:
	_definition = definition
	_state = state
	_message.text = tr("ui.monster.hold")
	_refresh()
	show()


func level_up() -> void:
	_apply(_state.level_up(_definition.id, _leveling, _weekly_cap(), clock.call()))


func awaken() -> void:
	_apply(_state.awaken(_definition, _upgrades, clock.call()))


func get_stats_text() -> String:
	return _stats.text


func get_level_text() -> String:
	return _level.text


func get_level_cost_text() -> String:
	return _level_cost.text


func get_stars_text() -> String:
	return _stars.text


func get_stars_cost_text() -> String:
	return _stars_cost.text


func get_message_text() -> String:
	return _message.text


func get_level_button() -> LongPressButton:
	return _level_button


func get_awaken_button() -> LongPressButton:
	return _awaken_button


func get_back_button() -> Button:
	return _back_button


func _apply(errors: PackedStringArray) -> void:
	if errors.is_empty():
		_message.text = tr("ui.monster.done")
		_refresh()
		upgraded.emit()
	else:
		push_warning("monster: %s" % "; ".join(errors))


func _refresh() -> void:
	var id := _definition.id
	var owned := _state.get_monster(id)
	_name.text = tr("monster.%s.name" % id)
	_portrait.show_monster(id, _definition.element, true)
	_show_stats(owned)
	_show_level(owned)
	_show_awakening(owned)


func _show_stats(owned: Dictionary) -> void:
	# Same order as in a fight: level, awakening and relics, then stat talents.
	var current := _talents.boosted(
			_upgrades.combat_definition(_definition, owned, _level_growth), owned["talents"])
	var lines: PackedStringArray = []
	for stat in STATS:
		lines.append(tr("ui.grimoire.%s" % stat) % NumberFormat.compact(current.get(stat)))
	_stats.text = "\n".join(lines)


func _show_level(owned: Dictionary) -> void:
	var level: int = owned["level"]
	var cap := _leveling.max_level(_weekly_cap(), _state.get_storyteller_rank())
	_level.text = tr("ui.monster.level") % [level, cap]
	var maxed := level >= cap
	if maxed:
		_level_cost.text = tr("ui.monster.level_max")
	else:
		_level_cost.text = "\n".join([
				_have_need("ui.monster.xp", owned["xp"], _leveling.xp_to_next(level)),
				_have_need("ui.monster.gold", _state.get_currency("gold"),
						_leveling.gold_to_next(level))])
	_level_button.disabled = not _copy().level_up(_definition.id, _leveling, _weekly_cap(),
			clock.call()).is_empty()


func _show_awakening(owned: Dictionary) -> void:
	var stars: int = owned["stars"]
	_stars.text = tr("ui.monster.stars") % [stars, PlayerState.STARS_MAX]
	if stars >= PlayerState.STARS_MAX:
		_stars_cost.text = tr("ui.monster.stars_max")
	else:
		var cost := _upgrades.awakening_cost(stars + 1)
		var essences := tr("ui.monster.essences") % tr("element.%s.name" % _definition.element)
		_stars_cost.text = "\n".join([
				_have_need("ui.monster.fragments", _state.get_fragments(_definition.id),
						cost["fragments"]),
				"%s : %s / %s" % [essences,
						NumberFormat.compact(_state.get_essence(_definition.element)),
						NumberFormat.compact(cost["essences"])]])
	_awaken_button.disabled = not _copy().awaken(_definition, _upgrades, clock.call()).is_empty()


## "<name> : <owned> / <cost>"
func _have_need(key: String, have: int, need: int) -> String:
	return "%s : %s / %s" % [tr(key), NumberFormat.compact(have), NumberFormat.compact(need)]


## A throwaway state, to ask the core whether an action would be accepted.
func _copy() -> PlayerState:
	return PlayerState.from_dict(_state.to_dict())


func _weekly_cap() -> int:
	return _leveling.level_cap(WEEKS_SINCE_LAUNCH)
