class_name MonsterScreen
extends ProgressionPanel
## Progression of one owned monster (E7-4): level and awakening, each showing what the player has
## against what it costs, confirmed by a long press (GDD §8: irreversible actions), and the way to
## its relics and talents (E7-6).

const LEVEL_GROWTH_ID := "stat_growth_per_level"
const STATS: Array[String] = ["hp", "atk", "def", "spd"]

## The level cap of the week given by the server, 0 if unknown; set by the owner.
var cap_source: Callable = func() -> int: return 0

var _leveling: Leveling
var _upgrades: Upgrades
var _talents: Talents
var _level_growth := 0.0
var _glossary := GlossaryRow.new()

@onready var _portrait: MonsterPortrait = %Portrait
@onready var _stats: Label = %Stats
@onready var _level: Label = %Level
@onready var _level_cost: Label = %LevelCost
@onready var _stars: Label = %Stars
@onready var _stars_cost: Label = %StarsCost
@onready var _relics_button: Button = %RelicsButton
@onready var _talents_button: Button = %TalentsButton
@onready var _relics: RelicPanel = %Relics
@onready var _talent_panel: TalentPanel = %TalentChoices
@onready var _awaken_button: LongPressButton = %AwakenButton
@onready var _level_button: LongPressButton = %LevelButton


func _ready() -> void:
	super()
	_stars_cost.add_sibling(_glossary)
	_glossary.show_terms(["stars", "relics", "talents", "gold", "essences", "fragments"])
	%Portrait.custom_minimum_size = MonsterPortrait.LARGE
	_awaken_button.text = tr("ui.monster.awaken")
	_level_button.text = tr("ui.monster.level_up")
	_relics_button.text = tr("ui.monster.relics")
	_talents_button.text = tr("ui.monster.talents")
	_hold_to_confirm(_level_button, level_up)
	_hold_to_confirm(_awaken_button, awaken)
	_relics_button.pressed.connect(open_panel.bind(_relics))
	_talents_button.pressed.connect(open_panel.bind(_talent_panel))
	for panel: ProgressionPanel in [_relics, _talent_panel]:
		panel.upgraded.connect(_on_panel_upgraded)


func setup(loader: DataLoader) -> void:
	_leveling = Leveling.load_from(loader)
	_upgrades = Upgrades.load_from(loader)
	_talents = Talents.load_from(loader)
	_level_growth = loader.load_table("balance")[LEVEL_GROWTH_ID]["value"]
	_relics.setup(loader)
	_talent_panel.setup(loader)


## Opens the relic or talent panel over this screen.
func open_panel(panel: ProgressionPanel) -> void:
	panel.clock = clock
	panel.show_monster(_definition, _state)


## Closes what is on top: a relic or talent panel, otherwise this screen.
func go_back() -> void:
	for panel: ProgressionPanel in [_relics, _talent_panel]:
		if panel.visible:
			panel.hide()
			return
	hide()


func level_up() -> void:
	_celebrate(_state.level_up(_definition.id, _leveling, _weekly_cap(), clock.call()))


func awaken() -> void:
	_celebrate(_state.awaken(_definition, _upgrades, clock.call()))


## A level or a star gained sparkles on the portrait.
func _celebrate(errors: PackedStringArray) -> void:
	if errors.is_empty():
		Motion.sparkle(_portrait)
		_portrait.hop()
	_apply(errors)



func get_glossary() -> GlossaryRow:
	return _glossary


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


func get_level_button() -> LongPressButton:
	return _level_button


func get_awaken_button() -> LongPressButton:
	return _awaken_button


func get_relics_button() -> Button:
	return _relics_button


func get_talents_button() -> Button:
	return _talents_button


func get_relic_panel() -> RelicPanel:
	return _relics


func get_talent_panel() -> TalentPanel:
	return _talent_panel


func _reset() -> void:
	_relics.hide()
	_talent_panel.hide()


func _on_panel_upgraded() -> void:
	_refresh()
	upgraded.emit()


func _refresh() -> void:
	var id := _definition.id
	var owned := _state.get_monster(id)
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
				_have_need("ui.monster.xp", owned["xp"], _leveling.xp_to_next(level, _weekly_cap())),
				_have_need("ui.monster.gold", _state.get_currency("gold"),
						_leveling.gold_to_next(level, _weekly_cap()))])
	_level_button.disabled = not _copy().level_up(_definition.id, _leveling, _weekly_cap(),
			clock.call()).is_empty()


func _show_awakening(owned: Dictionary) -> void:
	var stars: int = owned["stars"]
	_stars.text = tr("ui.monster.stars") % [stars, PlayerState.STARS_MAX]
	if stars >= PlayerState.STARS_MAX:
		_stars_cost.text = tr("ui.monster.stars_max")
	else:
		var cost := _upgrades.awakening_cost(stars + 1)
		_stars_cost.text = "\n".join([
				_have_need("ui.monster.fragments", _state.get_fragments(_definition.id),
						cost["fragments"]),
				_essence_line(cost["essences"])])
	_awaken_button.disabled = not _copy().awaken(_definition, _upgrades, clock.call()).is_empty()


## "<name> : <owned> / <cost>"
func _have_need(key: String, have: int, need: int) -> String:
	return "%s : %s / %s" % [tr(key), NumberFormat.compact(have), NumberFormat.compact(need)]


func _weekly_cap() -> int:
	var server_cap: int = cap_source.call()
	# Never given by the server: the cap of the launch week.
	return server_cap if server_cap > 0 else _leveling.level_cap(0)
