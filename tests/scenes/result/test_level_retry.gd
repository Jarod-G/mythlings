extends GutTest
## #916: after a defeat, level the team and fight again in one tap.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
const LEVEL := "archipelago_19"

var _main: Control
var _state: PlayerState


## Loses `LEVEL` with a level 1 team owning `souls` and `gold`.
func _lose(souls := 100000, gold := 100000) -> ResultScreen:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	for id in Campaign.load_from(DataLoader.new()).level_ids():
		if id == LEVEL:
			break
		data["campaign"]["stars"][id] = 1
	data["currencies"]["souls"] = souls
	data["currencies"]["gold"] = gold
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.show_campaign()
	_main.show_level_placement(LEVEL)
	_main.get_dialogue().skip()
	var team: Array[Dictionary] = []
	for unit: Dictionary in _state.get_team():
		team.append(unit)
	_main.get_placement().team_confirmed.emit(team)
	var fight: FightScreen = _main.get_fight()
	fight.result_delay = 0.0
	fight.get_replay().skip_to_result()
	await wait_process_frames(2)
	return fight.get_result_screen()


func test_the_offer_replaces_the_retry_as_main_button() -> void:
	var result := await _lose()
	var offer := result.get_level_retry()
	assert_not_null(offer)
	assert_true(offer.button.is_visible_in_tree())
	assert_eq(result.get_retry_button().theme_type_variation, &"GhostButton")
	assert_eq(result.get_retry_button().get_parent(), result.get_replay_button().get_parent())
	assert_true(offer.card.is_visible_in_tree())


func test_one_tap_pays_once_and_fights_again_in_the_same_places() -> void:
	var result := await _lose()
	var places := _state.get_team().map(func(unit: Dictionary) -> Array:
		return [unit["monster_id"], unit["row"], unit["col"]])
	var rules := TeamLeveling.load_from(DataLoader.new())
	var plan := rules.plan(_state, TEAM, TeamLeveling.MAX, 0)
	var souls := _state.get_currency("souls")
	var gold := _state.get_currency("gold")
	var first: FightScreen = _main.get_fight()
	var offer := result.get_level_retry()
	offer.button.pressed.emit()
	offer.button.pressed.emit()
	assert_eq(_state.get_currency("souls"), souls - plan["souls"])
	assert_eq(_state.get_currency("gold"), gold - plan["gold"])
	await wait_seconds(LevelRetry.SHOW_SECONDS + 0.3)
	assert_ne(_main.get_fight(), first)
	assert_eq(_state.get_team().map(func(unit: Dictionary) -> Array:
		return [unit["monster_id"], unit["row"], unit["col"]]), places)


func test_nothing_to_pay_leaves_the_screen_as_it_was() -> void:
	var result := await _lose(0, 0)
	assert_null(result.get_level_retry())
	assert_eq(result.get_retry_button().theme_type_variation, &"PrimaryButton")


func test_still_short_under_80_percent() -> void:
	assert_true(DefeatTips.still_short(79, 100))
	assert_false(DefeatTips.still_short(80, 100))


func test_the_row_holds_on_the_screen() -> void:
	var result := await _lose()
	assert_false(result.get_replay_button().visible)
	assert_false(result.get_summary_button().visible)
	await wait_process_frames(4)
	for button: Button in [result.get_retry_button(), result.get_home_button()]:
		assert_gte(button.get_global_rect().position.x, _main.global_position.x)
		assert_lte(button.get_global_rect().end.x, _main.global_position.x + 360.0)
