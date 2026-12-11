extends GutTest
## E12-8: a fresh save walked through the first session, then every other tutorial trigger of
## `tutorials.csv` as the player reaches it. Fails when a step of the data never shows.

const MAIN := "res://scenes/main.tscn"
const PATH := "user://test_new_player_walk.cfg"
const NOW := 1796083200

var _main: Control
var _guide: TutorialGuide
var _frame: Control
var _now := NOW
var _seen := {}  # step id -> true


func before_all() -> void:
	DirAccess.remove_absolute(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


## Starts the app on `state`, keeping the tutorial progress of the launches before.
func _launch(state: PlayerState) -> void:
	if _frame:
		_frame.free()
	_frame = Control.new()
	_frame.size = Vector2(360, 640)
	add_child_autofree(_frame)
	_main = load(MAIN).instantiate()
	_main.player = state
	_main.tutorial = TutorialProgress.new(PATH)
	_main.clock = func() -> int: return _now
	_main.quit_app = func() -> void: pass
	_frame.add_child(_main)
	_guide = _main.get_guide()
	_guide.step_started.connect(func(step: String) -> void: _seen[step] = true)
	await wait_process_frames(3)
	_main.get_dialogue().skip()
	_main.get_expedition_popup().hide()
	await wait_process_frames(3)


## Reads every line waiting on the screen shown.
func _read() -> void:
	for i in 4:
		await wait_process_frames(3)
		if not _guide.visible:
			return
		_guide.advance()


func _first_session() -> void:
	await wait_process_frames(3)
	assert_eq(_guide.get_shown(), "first_session")
	_main.get_play_button().pressed.emit()
	await wait_process_frames(3)
	var map: CampaignScreen = _main.get_campaign()
	map.get_current_cell().pressed.emit()
	await wait_process_frames(3)
	map.get_level_panel().get_fight_button().pressed.emit()
	await wait_process_frames(2)
	_main.get_dialogue().skip()
	await wait_process_frames(3)
	_main.get_placement().get_confirm_button().pressed.emit()
	await wait_process_frames(3)
	var fight: FightScreen = _main.get_fight()
	fight.result_delay = 0.0
	fight.get_replay().step(1000.0)
	await wait_process_frames(3)
	_main.show_home()
	_main.get_dialogue().skip()
	await wait_process_frames(3)
	_main.get_nav_bar().get_tab_button("team").pressed.emit()
	await wait_process_frames(3)


## The same player a few days later: levels to buy, a fragment, a relic, every mode open.
func _later(state: PlayerState) -> PlayerState:
	var data := state.to_dict()
	var owned: Array = data["monsters"].keys()
	data["storyteller"]["rank"] = 10
	for id in Campaign.load_from(DataLoader.new()).region_level_ids("amber_dunes"):
		data["campaign"]["stars"][id] = 1
	data["currencies"]["gold"] = 100000
	data["currencies"]["souls"] = 100000
	data["fragments"][owned[0]] = 1
	data["monsters"][owned[0]]["relics"] = [{"stat": "atk", "plus": 0}, null]
	# Off the team: it goes on expedition, which fills the chest.
	data["monsters"]["scarab_ward"] = {"level": 1, "stars": 1, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	var later := PlayerState.from_dict(data)
	assert_not_null(later)
	return later


func test_every_tutorial_step_shows_to_a_new_player() -> void:
	var state := PlayerState.new_game(NOW)
	StarterTeam.load_from(DataLoader.new()).grant(state, NOW)
	await _launch(state)
	await _first_session()
	await _read()

	await _launch(_later(_main.player))
	# Two hours away, and one quest done.
	_now = NOW + 7200
	_main._refresh_chest()
	var quest: String = _main.player.get_dailies()["quests"][0]["id"]
	_main.player.add_quest_progress(quest, 100,
			Dailies.load_from(DataLoader.new()).quest(quest)["goal"], _now)
	var monster: String = _main.player.get_monster_ids()[0]
	# Twice round the screens: a chain gives one line per visit.
	for turn in 3:
		_main.show_home()
		await _read()
		_main.show_tab("team")
		await _read()
		_main.show_tab("grimoire")
		await _read()
		_main.get_grimoire().open_sheet(monster)
		await _read()
		for tab: String in ["well", BossScreen.ECHO, BossScreen.TITAN]:
			_main.show_tab(tab)
			await _read()
		_main.show_leaderboard("well", "well")
		await _read()

	var steps: Array = DataLoader.new().load_table("tutorials").keys()
	assert_gt(steps.size(), 20, "the data was read")
	var missing := steps.filter(func(id: String) -> bool: return not _seen.has(id))
	assert_eq(missing, [], "steps never shown")
