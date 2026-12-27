class_name LevelPanel
extends PanelContainer
## One campaign level (E5-2, E12-2): its capturable monsters with their state, chance per win and
## Thread of Fate, its rewards, the
## fight button and, on a 3 star level, the sweep button. Display only: rules come from the core.

signal fight_requested(level_id: String)
signal sweep_requested(level_id: String)
signal closed

const PORTRAIT_SIZE := Vector2(48, 48)

var _campaign: Campaign
var _catalog: MonsterCatalog
var _capture: CaptureRules
var _sweep_limit := 0
var _level_id := ""
var _captures := {}  # monster id -> Label

@onready var _title: Label = %Title
@onready var _info: CostLabel = CostLabel.replace(%Info)
@onready var _list: VBoxContainer = %Captures
@onready var _result: CostLabel = CostLabel.replace(%Result)
@onready var _fight_button: Button = %FightButton
@onready var _sweep_button: Button = %SweepButton
@onready var _close_button: Button = %CloseButton

## Fight again by itself after each win; offered on a won level only.
var _auto_button := Button.new()


func _ready() -> void:
	%CapturesTitle.text = tr("ui.campaign.captures")
	_fight_button.text = tr("ui.campaign.fight")
	_auto_button.text = tr("ui.auto.toggle")
	_auto_button.toggle_mode = true
	_auto_button.custom_minimum_size = Vector2(0, 48)
	_fight_button.add_sibling(_auto_button)
	_fight_button.get_parent().move_child(_auto_button, _fight_button.get_index())
	_close_button.text = tr("ui.campaign.back")
	_fight_button.pressed.connect(func() -> void: fight_requested.emit(_level_id))
	_sweep_button.pressed.connect(func() -> void: sweep_requested.emit(_level_id))
	_close_button.pressed.connect(func() -> void: closed.emit())


func setup(loader: DataLoader, campaign: Campaign) -> void:
	_campaign = campaign
	_catalog = MonsterCatalog.load_from(loader)
	_capture = CaptureRules.load_from(loader)
	_sweep_limit = int(loader.load_table("economy")[Campaign.SWEEP_LIMIT_ID]["value"])
	_leveling = Leveling.load_from(loader)


## The server's level cap, 0 while unknown; set by the owner.
var cap_source: Callable = func() -> int: return 0
var _leveling: Leveling


## Shows `level_id` for `state`; `day` is today's game day, for the sweeps left.
func show_level(level_id: String, state: PlayerState, day: String) -> void:
	_level_id = level_id
	var level := _campaign.level(level_id)
	_title.text = tr("ui.campaign.level") % level["number"]
	if level["guardian"]:
		# Two lines: on one, the title runs under the "?" of the screen.
		_title.text += "\n" + tr("ui.campaign.guardian")
	var lines := PackedStringArray([tr("ui.campaign.enemy_level") % level["enemy_level"],
			tr("ui.campaign.rewards") % [level["gold"], level["souls"]]])
	# A Titan not yet beaten tells what its defeat brings.
	if _leveling.raising_titan(state, cap_source.call()) == level_id:
		lines.append(tr("ui.level_cap.promise")
				% _leveling.titan_cap(_leveling.titans_beaten(state) + 1))
	_info.show_cost("\n".join(lines))
	_show_captures(level["captures"], state)
	var team_size := state.get_team().size()
	var complete := team_size == CombatLogValidator.PLAYER_TEAM_SIZE
	_fight_button.disabled = not complete
	_auto_button.visible = state.get_level_stars(level_id) > 0
	_auto_button.disabled = not complete
	_auto_button.button_pressed = false
	_result.show_cost("" if complete else (tr("ui.campaign.need_team")
			% CombatLogValidator.PLAYER_TEAM_SIZE))
	var left := _campaign.sweeps_left(state, day)
	_sweep_button.visible = state.get_level_stars(level_id) >= Campaign.STARS_MAX
	_sweep_button.disabled = left <= 0 or team_size == 0
	_sweep_button.text = tr("ui.campaign.sweep") % [left, _sweep_limit]
	show()


## Lists what a sweep gave (the result of `Campaign.sweep`).
func show_rewards(result: Dictionary) -> void:
	var lines := PackedStringArray([tr("ui.campaign.gained") % [result["gold"], result["souls"]]])
	for capture: Dictionary in result["captures"]:
		if capture.get("captured", false):
			var monster := tr("monster.%s.name" % capture["monster_id"])
			lines.append(tr("ui.campaign.new_monster") % monster if capture["new"]
					else tr("ui.campaign.fragments") % [monster, capture["fragments"]])
	_result.show_cost("\n".join(lines))


func get_info_text() -> String:
	return _info.get_plain()


func get_level_id() -> String:
	return _level_id


func get_capture_ids() -> Array:
	return _captures.keys()


func get_capture_text(monster_id: String) -> String:
	return _captures[monster_id].text


func get_result_text() -> String:
	return _result.get_plain()


func get_auto_button() -> Button:
	return _auto_button


## True when the player chose to repeat the level by itself.
func is_auto() -> bool:
	return _auto_button.visible and _auto_button.button_pressed


func get_fight_button() -> Button:
	return _fight_button


func get_sweep_button() -> Button:
	return _sweep_button


func get_close_button() -> Button:
	return _close_button


func _show_captures(ids: Array, state: PlayerState) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_captures.clear()
	for id: String in ids:
		var definition := _catalog.get_def(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_list.add_child(row)
		var portrait := MonsterPortrait.new()
		portrait.usual_colours = true
		portrait.custom_minimum_size = PORTRAIT_SIZE
		row.add_child(portrait)
		portrait.show_monster(id, definition.element, state.owns(id))
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var status := tr("ui.capture.status.%s" % Grimoire.status(state, id))
		var thread := tr("ui.campaign.thread") % [state.get_thread_of_fate(id),
				_capture.guaranteed_at(definition.rarity)]
		label.text = "%s · %s\n%s\n%s" % [tr("monster.%s.name" % id), status,
				tr("ui.capture.chance") % NumberFormat.percent(_capture.chance(definition.rarity)),
				thread]
		row.add_child(label)
		_captures[id] = label
