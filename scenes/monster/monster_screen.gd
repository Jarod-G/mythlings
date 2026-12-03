class_name MonsterScreen
extends ProgressionPanel
## Progression of one owned monster (E7-4): level and awakening, each showing what the player has
## against what it costs, confirmed by a long press (GDD §8: irreversible actions), and the way to
## its relics and talents (E7-6). Embedded in the sheet's stats tab (E10-31): holding "Niveau +1"
## goes on level after level, and the next level's gain shows under its cost.

const LEVEL_GROWTH_ID := "stat_growth_per_level"
const STATS: Array[String] = ["hp", "atk", "def", "spd"]
## Seconds between two levels while the button stays held.
const REPEAT_SECONDS := 0.25

## The level cap of the week given by the server, 0 if unknown; set by the owner.
var cap_source: Callable = func() -> int: return 0

var _leveling: Leveling
var _upgrades: Upgrades
var _talents: Talents
var _level_growth := 0.0
var _glossary := GlossaryRow.new()
var _insight: TeamInsight
var _gain := Label.new()
## The "!" on the button of each action that can be paid now, by `TeamInsight.available_actions`.
var _action_badges := {}
var _level_text := ""
var _stars_text := ""
## Souls owned over the Souls the next level needs; gold when it is ready.
var _progress_bar := ProgressBar.new()
var _repeat := Timer.new()
var _embedded := false

@onready var _portrait: MonsterPortrait = %Portrait
@onready var _stats: Label = %Stats
@onready var _level: Label = %Level
@onready var _level_cost: CostLabel = CostLabel.replace(%LevelCost)
@onready var _stars: Label = %Stars
@onready var _stars_cost: CostLabel = CostLabel.replace(%StarsCost)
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
	_repeat.wait_time = REPEAT_SECONDS
	_repeat.timeout.connect(_repeat_level)
	add_child(_repeat, false, Node.INTERNAL_MODE_BACK)
	_level_button.long_pressed.connect(func() -> void: _repeat.start())
	_level_button.button_up.connect(_repeat.stop)
	_gain.theme_type_variation = &"SmallLabel"
	_gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_cost.add_sibling(_gain)
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 8)
	_progress_bar.theme_type_variation = &"EnergyBar"
	_level_cost.add_sibling(_progress_bar)
	_action_badges["level"] = Badge.attach_alert(_level_button)
	_action_badges["awaken"] = Badge.attach_alert(_awaken_button)
	_action_badges["talent"] = Badge.attach_alert(_talents_button)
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
	_insight = TeamInsight.load_from(loader)


## Lays the screen out for the sheet's stats tab: no name, portrait, glossary or back button (the
## sheet has them), each action under what it costs. The relic and talent panels, too tall for the
## tab, open over `host`.
func embed(host: Control) -> void:
	quiet = true
	get_relics_button().get_parent().get_parent().add_theme_constant_override("separation", 4)
	_level.get_parent().add_theme_constant_override("separation", 4)
	for panel: ProgressionPanel in [_relics, _talent_panel]:
		panel.quiet = true
		panel.reparent(host)
		panel.owner = host
		panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visibility_changed.connect(func() -> void:
		if not visible:
			_reset())
	_embedded = true
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	# Level and stars are in the sheet's header.
	for node: Control in [%Name, _portrait.get_parent(), _glossary, get_back_button(), _level,
			_stars]:
		node.hide()
	var progress: Container = _level.get_parent()
	for entry: Array in [[_level_button, _gain], [_awaken_button, _stars_cost]]:
		var button: Button = entry[0]
		button.reparent(progress)
		button.owner = self
		button.custom_minimum_size = Vector2(200, 48)
		progress.move_child(button, entry[1].get_index() + 1)


## True while a relic or talent panel is open.
func has_open_panel() -> bool:
	return _relics.visible or _talent_panel.visible


func get_gain_text() -> String:
	return _gain.text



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


## One more level while the button is held, until the core refuses.
func _repeat_level() -> void:
	if _level_button.disabled or not is_visible_in_tree():
		_repeat.stop()
	else:
		level_up()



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
	return _level_cost.get_plain()


func get_stars_text() -> String:
	return _stars.text


func get_stars_cost_text() -> String:
	return _stars_cost.get_plain()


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
	_show_action_badges()
	if _embedded:
		_message.visible = _message.text != ""
		_level_cost.show_cost(_level_text.replace("\n", "  ·  "))
		_stars_cost.show_cost(_stars_text.replace("\n", "  ·  "))
	else:
		_level_cost.show_cost(_level_text)
		_stars_cost.show_cost(_stars_text)


func _show_action_badges() -> void:
	var actions := _insight.available_actions(_state, _definition.id, cap_source.call())
	for action: String in _action_badges:
		_action_badges[action].visible = action in actions


## True when the button of `action` ("level", "awaken", "talent") shows its "!".
func has_action_badge(action: String) -> bool:
	return _action_badges[action].visible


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
		_level_text = tr("ui.monster.level_max")
	else:
		_level_text = "\n".join([
				_have_need("souls", _state.get_currency("souls"), _leveling.souls_to_next(level, _weekly_cap())),
				_have_need("gold", _state.get_currency("gold"),
						_leveling.gold_to_next(level, _weekly_cap()))])
	_gain.visible = not maxed
	_show_progress(level, maxed)
	if not maxed:
		var gain := _insight.level_gain(_state, _definition.id)
		_gain.text = " · ".join(PackedStringArray(gain.keys().map(
				func(stat: String) -> String:
					return tr("ui.grimoire.%s" % stat) % ("+" + NumberFormat.compact(gain[stat])))))
	_level_button.disabled = not _copy().level_up(_definition.id, _leveling, _weekly_cap(),
			clock.call()).is_empty()


## Full at the level cap; otherwise the Souls owned against the Souls needed, in gold once the
## level can be bought.
func _show_progress(level: int, maxed: bool) -> void:
	var need := 1 if maxed else _leveling.souls_to_next(level, _weekly_cap())
	var have: int = need if maxed else _state.get_currency("souls")
	_progress_bar.value = 100.0 * clampf(float(have) / maxf(need, 1.0), 0.0, 1.0)
	var ready := not maxed and _copy().level_up(_definition.id, _leveling, _weekly_cap(),
			clock.call()).is_empty()
	_progress_bar.theme_type_variation = &"ReadyBar" if ready or maxed else &"EnergyBar"


func get_level_bar() -> ProgressBar:
	return _progress_bar


func _show_awakening(owned: Dictionary) -> void:
	var stars: int = owned["stars"]
	_stars.text = tr("ui.monster.stars") % [stars, PlayerState.STARS_MAX]
	if stars >= PlayerState.STARS_MAX:
		_stars_text = tr("ui.monster.stars_max")
	else:
		var cost := _upgrades.awakening_cost(stars + 1)
		_stars_text = "\n".join([_fragment_line(stars + 1, cost["fragments"]),
				_essence_line(cost["essences"])])
	_awaken_button.disabled = not _copy().awaken(_definition, _upgrades, clock.call()).is_empty()


## The fragments owned against the cost, or, when awakening shards make up for the missing ones,
## what would be paid.
func _fragment_line(stars: int, need: int) -> String:
	var held := _state.get_fragments(_definition.id)
	var payment := _upgrades.fragment_payment(stars, held)
	var shards: int = payment["shards"]
	if shards == 0 or not payment["covered"] or _state.get_currency("awakening_shards") < shards:
		return _have_need("fragments", held, need)
	return tr("ui.monster.shard_cost") % [NumberFormat.compact(payment["fragments"]),
			NumberFormat.compact(shards)]


## "<icon> <owned> / <cost>", in the danger colour when the cost is not met.
func _have_need(currency: String, have: int, need: int) -> String:
	return CostLabel.danger("{%s} %s / %s" % [currency, NumberFormat.compact(have),
			NumberFormat.compact(need)], have < need)


func _weekly_cap() -> int:
	var server_cap: int = cap_source.call()
	# Never given by the server: the cap of the launch week.
	return server_cap if server_cap > 0 else _leveling.level_cap(0)
