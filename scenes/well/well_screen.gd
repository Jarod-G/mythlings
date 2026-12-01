class_name WellScreen
extends Control
## The Well tab (E5-4): every floor on one vertical path going down, scrolled to the current one,
## Guardian floors with their reward. The button starts the current floor: the owner shows
## placement, then `fight` lets the core `Well` fight it.

## The player wants to place the team for the current floor.
signal fight_requested
## "Back": to the Événements tab.
signal back_requested
## The player wants to see the leaderboards.
signal leaderboard_requested

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Seed of a Guardian's capture roll, swappable in tests.
var seed_source: Callable = func() -> int: return hash([clock.call(), Time.get_ticks_usec()])
## The server's reference rank (Wind of the Ancients), 0 while unknown.
var rank_source: Callable = func() -> int: return 0

var _well: Well
var _state: PlayerState
var _wind := Label.new()
var _back := Button.new()
var _steps: Array[WellStep] = []  # index = floor - 1

@onready var _title: Label = %Title
@onready var _scroll: ScrollContainer = %Scroll
@onready var _path: VBoxContainer = %Path
@onready var _hint: Label = %Hint
@onready var _fight_button: Button = %FightButton


func _ready() -> void:
	_title.text = tr("ui.mode.well")
	_wind.theme_type_variation = &"SectionLabel"
	_wind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_sibling(_wind)
	%LeaderboardButton.text = tr("ui.leaderboard.open")
	%LeaderboardButton.pressed.connect(func() -> void: leaderboard_requested.emit())
	%LeaderboardButton.size_flags_horizontal = SIZE_SHRINK_CENTER
	_fight_button.pressed.connect(func() -> void: fight_requested.emit())
	_back.pressed.connect(func() -> void: back_requested.emit())
	ScreenTemplate.apply(_title.get_parent(), _title, _back)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_well = Well.load_from(loader)
	for i in _well.floor_count():
		var step := WellStep.new()
		_path.add_child(step)
		_steps.append(step)


## Redraws the path for `state` and scrolls to the current floor.
func show_state(state: PlayerState) -> void:
	_state = state
	_well.reference_rank = rank_source.call()
	WindLabel.show_wind(_wind, _well.wind(state))
	var current := _well.next_floor(state)
	for i in _steps.size():
		var number := i + 1
		var progress := WellStep.Progress.COMING
		if number == current:
			progress = WellStep.Progress.CURRENT
		elif number <= state.get_well_floor():
			progress = WellStep.Progress.CLEARED
		var ends: Array[bool] = [i == 0, number == _steps.size()]
		_steps[i].show_floor(_describe(number, progress), progress,
				_well.get_floor(number)["guardian"], ends)
	var complete := state.get_team().size() == CombatLogValidator.PLAYER_TEAM_SIZE
	_fight_button.disabled = current == 0 or not complete
	_fight_button.text = tr("ui.well.done") if current == 0 else tr("ui.well.fight") % current
	_hint.text = "" if complete else (tr("ui.well.need_team")
			% CombatLogValidator.PLAYER_TEAM_SIZE)
	_hint.visible = not complete
	_scroll_to(current if current > 0 else _steps.size())


## Fights the current floor with `team` (C1 units). Returns the result of `Well.fight`.
func fight(team: Array[Dictionary]) -> Dictionary:
	_well.reference_rank = rank_source.call()
	return _well.fight(_state, team, Rng.new(seed_source.call()), clock.call())


## The floor to fight, 0 once the last one is cleared.
func next_floor() -> int:
	return _well.next_floor(_state)


## The saved team as a placement roster: C1 units, already on their cells.
func team_roster() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	roster.assign(_state.get_team())
	return roster


func get_step_count() -> int:
	return _steps.size()


func get_step(number: int) -> WellStep:
	return _steps[number - 1]


func get_scroll() -> ScrollContainer:
	return _scroll


func get_wind_text() -> String:
	return _wind.text if _wind.visible else ""


func get_hint_text() -> String:
	return _hint.text


func get_back_button() -> Button:
	return _back


func get_leaderboard_button() -> Button:
	return %LeaderboardButton


func get_fight_button() -> Button:
	return _fight_button


func _describe(number: int, progress: WellStep.Progress) -> String:
	var data := _well.get_floor(number)
	var title := tr("ui.well.floor") % number
	if progress == WellStep.Progress.CLEARED:
		title += " · " + tr("ui.well.cleared")
	elif progress == WellStep.Progress.CURRENT:
		title += " · " + tr("ui.well.here")
	if not data["guardian"]:
		return title
	return "%s\n%s\n%s" % [title,
			tr("ui.well.guardian") % tr("monster.%s.name" % data["capture"]),
			tr("ui.well.reward") % [data["gold"], data["mist_shards"]]]


## Centers floor `number`, once the containers have their sizes.
func _scroll_to(number: int) -> void:
	await get_tree().process_frame
	_scroll.scroll_vertical = int((number - 1) * WellStep.HEIGHT
			- (_scroll.size.y - WellStep.HEIGHT) / 2.0)
