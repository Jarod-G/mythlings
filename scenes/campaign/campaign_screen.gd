class_name CampaignScreen
extends Control
## The campaign map (E5-2): one region at a time, its levels with stars and locks; a tap opens the
## level panel. Starting a level goes to placement (the owner switches screens), then `fight` saves
## that placement as the team and lets the core `Campaign` fight it.

signal home_requested
## The player wants to place the team for this level.
signal fight_requested(level_id: String)

const COLUMNS := 4

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Seed of the next fight or sweep, swappable in tests.
var seed_source: Callable = func() -> int: return hash([clock.call(), Time.get_ticks_usec()])
## The server's reference rank (Wind of the Ancients), 0 while unknown.
var rank_source: Callable = func() -> int: return 0

var _campaign: Campaign
var _state: PlayerState
var _region_buttons := {}  # region -> Button
var _cells := {}  # level id -> LevelCell, of the shown region
var _wind := Label.new()

@onready var _title: Label = %Title
@onready var _regions: HBoxContainer = %Regions
@onready var _grid: GridContainer = %Grid
@onready var _back_button: Button = %BackButton
@onready var _panel: LevelPanel = %LevelPanel


func _ready() -> void:
	_title.text = tr("ui.mode.campaign")
	_wind.theme_type_variation = &"SectionLabel"
	_wind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_sibling(_wind)
	_back_button.text = tr("ui.campaign.back")
	_back_button.pressed.connect(func() -> void: home_requested.emit())
	_grid.columns = COLUMNS
	_panel.fight_requested.connect(func(id: String) -> void: fight_requested.emit(id))
	_panel.sweep_requested.connect(sweep)
	_panel.closed.connect(close_level)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_campaign = Campaign.load_from(loader)
	_panel.setup(loader, _campaign)
	var group := ButtonGroup.new()
	for region in _campaign.regions():
		var button := Button.new()
		button.text = tr("region.%s.name" % region)
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 48)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(show_region.bind(region))
		_regions.add_child(button)
		_region_buttons[region] = button


## Opens the map on the region of the furthest open level.
func show_state(state: PlayerState) -> void:
	_campaign.reference_rank = rank_source.call()
	WindLabel.show_wind(_wind, _campaign.wind(state))
	_state = state
	_panel.hide()
	var current := _campaign.regions()[0]
	for id in _campaign.level_ids():
		if _campaign.is_unlocked(id, state):
			current = _campaign.level(id)["region"]
	show_region(current)


func show_region(region: String) -> void:
	for other: String in _region_buttons:
		_region_buttons[other].set_pressed_no_signal(other == region)
		_region_buttons[other].theme_type_variation = &"PrimaryButton" if other == region else &""
	for cell: LevelCell in _cells.values():
		_grid.remove_child(cell)
		cell.queue_free()
	_cells.clear()
	for id in _campaign.region_level_ids(region):
		var cell := LevelCell.new()
		_grid.add_child(cell)
		_cells[id] = cell
		cell.pressed.connect(open_level.bind(id))
	_refresh_cells()


func open_level(level_id: String) -> void:
	_panel.show_level(level_id, _state, GameDay.of(clock.call()))


func get_wind_text() -> String:
	return _wind.text if _wind.visible else ""


func close_level() -> void:
	_panel.hide()


func sweep(level_id: String) -> void:
	var now: int = clock.call()
	_campaign.reference_rank = rank_source.call()
	var result := _campaign.sweep(_state, level_id, GameDay.of(now), Rng.new(seed_source.call()), now)
	if not result["errors"].is_empty():
		push_warning("campaign: %s" % "; ".join(result["errors"]))
	_refresh_cells()
	open_level(level_id)
	if result["errors"].is_empty():
		_panel.show_rewards(result)


## Saves `team` (C1 units) and fights `level_id` with it. Returns the result of `Campaign.fight`,
## or only its `errors` when the team is refused.
func fight(level_id: String, team: Array[Dictionary]) -> Dictionary:
	var now: int = clock.call()
	var errors := _state.set_team(team, now)
	if not errors.is_empty():
		return {"errors": errors}
	_campaign.reference_rank = rank_source.call()
	return _campaign.fight(_state, level_id, Rng.new(seed_source.call()), now)


## The saved team as a placement roster: C1 units, already on their cells.
func team_roster() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	roster.assign(_state.get_team())
	return roster


func get_campaign() -> Campaign:
	return _campaign


func get_region_ids() -> Array:
	return _region_buttons.keys()


func get_shown_level_ids() -> Array:
	return _cells.keys()


func get_cell(level_id: String) -> LevelCell:
	return _cells.get(level_id)


func get_level_panel() -> LevelPanel:
	return _panel


func _refresh_cells() -> void:
	for id: String in _cells:
		_cells[id].show_level(_campaign.level(id)["number"], _state.get_level_stars(id),
				_campaign.is_unlocked(id, _state))
