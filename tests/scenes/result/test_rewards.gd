extends GutTest
## E5-11: the rewards on the result screen, and the hint after a defeat.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _state: PlayerState


## Wins or loses a campaign level with a team of `level` and returns the result screen.
func _fight(level_id: String, level: int) -> ResultScreen:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	for id in Campaign.load_from(DataLoader.new()).level_ids():
		if id == level_id:
			break
		data["campaign"]["stars"][id] = 1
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
	_main.show_level_placement(level_id)
	_main.get_dialogue().skip()
	var team: Array[Dictionary] = []
	for unit: Dictionary in _state.get_team():
		unit["level"] = level
		team.append(unit)
	_main.get_placement().team_confirmed.emit(team)
	var fight: FightScreen = _main.get_fight()
	fight.result_delay = 0.0
	fight.get_replay().skip_to_result()
	await wait_process_frames(2)
	return fight.get_result_screen()


func test_a_win_shows_the_core_gains() -> void:
	var result := await _fight("dunes_02", 60)
	var list := result.get_rewards()
	list.finish()
	var texts := "\n".join(list.get_texts())
	assert_string_contains(texts, "%s +%d" % [tr("glossary.gold.title"),
			_state.get_currency("gold")])
	assert_string_contains(texts, tr("ui.reward.xp") % [tr("monster.ember_fox.name"),
			_state.get_monster("ember_fox")["xp"]])
	assert_eq(result.get_hint_text(), "")
	assert_true(result.get_next_button().visible)


func test_the_rows_come_one_after_another_and_a_tap_shows_all() -> void:
	var result := await _fight("dunes_02", 60)
	var list := result.get_rewards()
	list.play()
	assert_false(list.is_finished())
	var tap := InputEventMouseButton.new()
	tap.pressed = false
	list._gui_input(tap)
	assert_true(list.is_finished())


func test_a_defeat_gives_a_hint_and_no_rewards() -> void:
	var result := await _fight("archipelago_19", 1)
	assert_eq(result.get_rewards().get_texts().size(), 0)
	assert_eq(result.get_hint_text(), tr("ui.reward.defeat_hint"))


func test_the_screen_fits_with_every_row() -> void:
	var result := await _fight("dunes_10", 60)
	result.get_rewards().finish()
	await wait_process_frames(2)
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	for button: Button in [result.get_next_button(), result.get_replay_button(),
			result.get_home_button(), result.get_edit_team_button()]:
		assert_true(screen.encloses(button.get_global_rect()), button.text)


func test_currencies_essences_and_fragments_are_chips_with_their_icons() -> void:
	var list := RewardList.new()
	add_child_autofree(list)
	list.show_entries([{"kind": "currency", "id": "mist_shards", "amount": 3},
			{"kind": "essence", "element": "flame", "amount": 20},
			{"kind": "fragments", "monster_id": "ember_fox", "amount": 5}])
	list.finish()
	var chips := list.find_children("*", "CurrencyChip", true, false)
	assert_eq(chips.map(func(c: CurrencyChip) -> Texture2D: return c.get_icon()),
			[UiIcons.texture("currency_mist_shards"), UiIcons.texture("currency_essences"),
			UiIcons.texture("currency_fragments")])
	assert_eq(chips.map(func(c: CurrencyChip) -> String: return c.get_amount_text()),
			["+3", "+20", "+5"])
	assert_string_contains("\n".join(list.get_texts()), tr("element.flame.name"))
