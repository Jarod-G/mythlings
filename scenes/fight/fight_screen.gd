class_name FightScreen
extends Control
## One fight, end to end (E2-1, E2-4): the core simulates a C1 input, the replay scene plays the
## log, then the result screen offers to replay the same input. No game logic here: the outcome
## is whatever CombatEngine returns.

## The player asked to leave the result screen, back to where the fight came from.
signal leave_requested
## The player asked to go straight home from the result screen.
signal home_requested
## The player asked to go back to placement from the result screen.
signal edit_team_requested
## The pause menu is about to cover the fight (#908: the picture of a report is taken now).
signal pause_opening
signal report_requested
## The player asked for the next campaign level.
signal next_requested

## Time the last events stay visible before the result screen covers them.
@export var result_delay := 1.0

var _engine: CombatEngine
var _input: Dictionary
var _elements := {}
var _log: Dictionary
var _already_won := false
var _run := 0  # invalidates a pending result when the fight restarts
var _pause := PausePopup.new()
## The chosen fight speed, kept for the next fight (E10-46); swappable in tests.
var speed_store := FightSpeed.new()

@onready var _replay: CombatReplay = %CombatReplay
@onready var _result: ResultScreen = %ResultScreen


func _ready() -> void:
	_replay.speed_store = speed_store
	_replay.finished.connect(_on_replay_finished)
	_replay.pause_requested.connect(pause)
	add_child(_pause)
	_pause.resume_requested.connect(resume)
	_pause.restart_requested.connect(play)
	_pause.report_requested.connect(func() -> void: report_requested.emit())
	_pause.quit_requested.connect(func() -> void: edit_team_requested.emit())
	_result.replay_requested.connect(play)
	_result.leave_requested.connect(func() -> void: leave_requested.emit())
	_result.home_requested.connect(func() -> void: home_requested.emit())
	_result.edit_team_requested.connect(func() -> void: edit_team_requested.emit())
	_result.next_requested.connect(func() -> void: next_requested.emit())


## Starts the fight of a C1 `input`. `engine` and `elements` (monster_id -> element id) come from
## the data tables; both are built by FightScreen.load_engine / load_elements. Returns false when
## the core refuses the input.
func start(input: Dictionary, engine: CombatEngine, elements: Dictionary = {}) -> bool:
	_engine = engine
	_input = input.duplicate(true)
	_elements = elements
	_already_won = false
	return play()


## Trial (30/12): the player fires the ultimates of this fight. Call before `start`.
func play_by_hand(engine: CombatEngine) -> void:
	engine.by_hand = true
	_replay.chain_seconds = engine.combo_window
	_replay.resimulate = func(taps: Dictionary) -> Dictionary:
		_engine.casts = taps
		_log = _engine.simulate(_input)
		return _log


## Closed in any way: the notices kept back play.
func _exit_tree() -> void:
	Toast.release(get_tree())


## Simulates the current input again and replays it. "Skip to result" shows once the fight was won
## (GDD §5).
func play() -> bool:
	if _engine == null:
		return false
	_engine.casts = {}
	var combat_log := _engine.simulate(_input)
	if combat_log.is_empty():
		push_error("FightScreen: %s" % "; ".join(_engine.errors))
		return false
	_run += 1
	_log = combat_log
	# Nothing covers a fight: the notices wait for the result (#901).
	Toast.hold(get_tree())
	_pause.hide()
	_result.hide()
	_result.set_summary(FightSummary.of(_log), _input.get("mode") == "boss", _elements)
	_replay.rival_forms = _rival_forms()
	_replay.setup(_log, _elements, _already_won)
	_replay.get_boss_bar().set_affix(_input.get("affix", ""))
	return true


## Only an Arena defense comes with stars.
func _rival_forms() -> Dictionary:
	var forms := {}
	for unit: Dictionary in _input.get("teams", {}).get("enemy", []):
		forms[unit["monster_id"]] = AwakenedForm.stage_of(int(unit.get("stars", 0)),
				PlayerState.STARS_MAX, true)
	return forms


## Stops the replay and opens the pause menu. Nothing once the replay is over.
func pause() -> void:
	if not _replay.can_pause():
		return
	_replay.set_paused(true)
	pause_opening.emit()
	_pause.open()


func resume() -> void:
	_pause.hide()
	_replay.set_paused(false)


## Android back (E10-28): pauses a running fight, or steps back in the pause menu. False once the
## replay is over: the caller then leaves the fight.
func back() -> bool:
	if _result.visible and _result.get_summary_panel() and _result.get_summary_panel().visible:
		_result.get_summary_panel().close()
		return true
	if _pause.visible:
		_pause.back()
		return true
	if not _replay.can_pause():
		return false
	pause()
	return true


## `confirm` asks again before quitting: the fight took an attempt.
func set_quit_confirmation(confirm: bool) -> void:
	_pause.confirm_quit = confirm


func get_pause_popup() -> PausePopup:
	return _pause


## Where the fight happens, for its scenery (E10-20).
func set_place(place: String, element := "") -> void:
	_replay.set_place(place, element)


func get_log() -> Dictionary:
	return _log


func get_replay() -> CombatReplay:
	return _replay


func get_result_screen() -> ResultScreen:
	return _result


static func load_engine() -> CombatEngine:
	return CombatEngine.load_from(DataLoader.new())


## monster_id -> element id, for every monster and enemy of the data tables.
static func load_elements() -> Dictionary:
	var loader := DataLoader.new()
	var elements := {}
	for table: String in ["monsters", "enemies"]:
		var rows := loader.load_table(table)
		for id: String in rows:
			elements[id] = rows[id]["element"]
	return elements


func _on_replay_finished(end_event: Dictionary) -> void:
	if end_event.get("winner", "") == "player":
		_already_won = true
	if result_delay > 0.0:
		# Connected rather than awaited: leaving the screen simply drops the pending result.
		# A duo that ends the fight is seen to its hit (#800).
		var wait := maxf(result_delay, _replay.get_duo_moment().time_left())
		get_tree().create_timer(wait).timeout.connect(_show_result.bind(end_event, _run))
	else:
		_show_result(end_event, _run)


## Shows the result of fight number `run`, unless the fight restarted since.
func _show_result(end_event: Dictionary, run: int) -> void:
	if run == _run:
		if _engine.by_hand:
			_result.set_summary(FightSummary.of(_log), _input.get("mode") == "boss", _elements)
		_result.set_reward_speed(_replay.speed)
		_result.show_result(end_event)
		Toast.release(get_tree())
