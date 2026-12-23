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
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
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
	assert_string_contains(texts, "+%d" % _state.get_currency("gold"))
	assert_string_contains(texts, "+%d" % _state.get_currency("souls"))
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


func test_a_defeat_gives_the_power_gap_and_no_rewards() -> void:
	var result := await _fight("archipelago_19", 1)
	assert_eq(result.get_rewards().get_texts().size(), 0)
	assert_eq(result.get_hint_text(), "", "the summary replaces the generic hint")
	assert_string_contains("|".join(result.get_defeat_texts()), "Conseillée")
	assert_string_contains(result.get_life_text(), "de vie aux ennemis")
	assert_true(result.get_retry_button().visible)


## #794: the captures of a fight depend on its seed, so the worst one is set here: three owned
## monsters captured again, on a win with every other row.
func test_the_screen_fits_with_every_row() -> void:
	var result := await _fight("dunes_10", 60)
	var entries: Array = [{"kind": "stars", "value": 3},
			{"kind": "currency", "id": "gold", "amount": 440},
			{"kind": "currency", "id": "souls", "amount": 2800},
			{"kind": "currency", "id": "cloth", "amount": 3},
			{"kind": "storyteller", "amount": 280, "rank": 2, "rank_up": 1}]
	for id: String in ["lantern_wisp", "granite_ram", "tide_sprite"]:
		entries.append({"kind": "capture", "monster_id": id, "new": false, "fragments": 10})
	result.set_rewards(entries)
	result.get_rewards().play()
	result.get_rewards().finish()
	await wait_process_frames(6)
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	for button: Button in [result.get_next_button(), result.get_replay_button(),
			result.get_home_button(), result.get_leave_button(), result.get_edit_team_button()]:
		assert_true(screen.encloses(button.get_global_rect()), button.text)
	var scroll: ScrollContainer = result.get_rewards().get_parent().get_parent()
	assert_lte(result.get_rewards().size.y, scroll.size.y, "no scrolling for a normal fight")
	assert_lte(result.get_rewards().size.x, scroll.size.x)


func test_gains_are_tiles_with_their_icons_and_numbers() -> void:
	var list := RewardList.new()
	add_child_autofree(list)
	list.show_entries([{"kind": "currency", "id": "mist_shards", "amount": 3},
			{"kind": "essence", "element": "flame", "amount": 20},
			{"kind": "fragments", "monster_id": "ember_fox", "amount": 5}])
	list.finish()
	var shards := tr(Glossary.title_key("mist_shards"))
	assert_eq(list.get_texts(), PackedStringArray(["+3 " + shards, "+20", "+5"]))
	var icons := list.find_children("*", "TextureRect", true, false).map(
			func(icon: TextureRect) -> Texture2D: return icon.texture)
	assert_has(icons, UiIcons.texture("currency_mist_shards", 24))
	assert_has(icons, UiIcons.texture("currency_fragments"))
	assert_eq(list.find_children("*", "ElementBadge", true, false).filter(
			func(badge: ElementBadge) -> bool: return badge.visible).size(), 1)


func test_stars_a_new_capture_and_a_ready_monster_stand_out() -> void:
	var list := RewardList.new()
	add_child_autofree(list)
	list.show_entries([{"kind": "stars", "value": 2},
			{"kind": "xp", "monster_id": "ember_fox", "amount": 30, "from": 80, "to": 110,
					"cost": 100, "level": 1, "ready": true},
			{"kind": "capture", "monster_id": "moss_toad", "new": true, "fragments": 0}])
	list.finish()
	var texts := list.get_texts()
	assert_eq(texts[0], "2/3")
	assert_string_contains(texts[1], "Niv +1")
	assert_string_contains(texts[1], "+30 XP")
	assert_string_contains(texts[2], "Capturé !")
	assert_string_contains(texts[2], tr("monster.moss_toad.name"))
	var stars: StarRow = list.find_children("*", "StarRow", true, false)[0]
	assert_eq(stars.earned, 2)
	assert_eq(stars.progress, 1.0)


## The very start of the pop is too small to draw: no engine error.
func test_a_star_just_appearing_draws_cleanly() -> void:
	var stars := StarRow.new()
	stars.earned = 3
	add_child_autofree(stars)
	for progress: float in [0.0, 0.00001, 0.01, 0.34, 1.0]:
		stars.progress = progress
		await wait_process_frames(2)
	assert_eq(stars.progress, 1.0)


func test_a_capture_a_duplicate_and_a_miss_are_told_apart() -> void:
	var list := RewardList.new()
	add_child_autofree(list)
	list.show_entries([{"kind": "capture", "monster_id": "moss_toad", "new": true, "fragments": 0},
			{"kind": "capture", "monster_id": "ember_fox", "new": false, "fragments": 5},
			{"kind": "thread", "monster_id": "granite_ram", "thread": 7, "guaranteed_at": 30}])
	list.finish()
	var texts := list.get_texts()
	assert_string_contains(texts[0], "Capturé !")
	assert_string_contains(texts[1], "+5")
	assert_false(texts[1].contains("Capturé !"), "side by side, the gain alone says it was owned")
	assert_eq(texts[2], tr("monster.granite_ram.short") + " Fil 7/30")


## E11-4: a capture shows the shared card, with the frame of its rarity.
func test_a_capture_uses_the_monster_card() -> void:
	var list := RewardList.new()
	add_child_autofree(list)
	list.show_entries([{"kind": "capture", "monster_id": "moss_toad", "new": true, "fragments": 0}])
	var cards := list.find_children("*", "MonsterCard", true, false)
	assert_eq(cards.size(), 1)
	var rarity := MonsterCatalog.load_from(DataLoader.new()).get_def("moss_toad").rarity
	assert_eq(cards[0].get_frame_color(), MonsterCard.RARITY_COLORS[rarity])
	assert_eq(cards[0].get_level_text(), "")


## The fight itself is random: these gains are the ones that must fit, a capture and two misses.
func test_a_capture_and_two_misses_fit_without_scrolling() -> void:
	var result := await _fight("dunes_10", 60)
	var entries: Array = [{"kind": "stars", "value": 3},
			{"kind": "currency", "id": "gold", "amount": 44},
			{"kind": "storyteller", "amount": 10, "rank": 1, "rank_up": 0},
			{"kind": "capture", "monster_id": "kodama_sprout", "new": true, "fragments": 0},
			{"kind": "thread", "monster_id": "lantern_wisp", "thread": 7, "guaranteed_at": 30},
			{"kind": "thread", "monster_id": "granite_ram", "thread": 70, "guaranteed_at": 75}]
	result.set_rewards(entries)
	result.get_rewards().finish()
	await wait_process_frames(3)
	var scroll: ScrollContainer = result.get_rewards().get_parent().get_parent()
	assert_lte(result.get_rewards().size.y, scroll.size.y)


## E13-5: a miss close to its sure capture is told in gold, with the Fil as a bar.
func test_a_near_miss_is_highlighted() -> void:
	assert_false(RewardList.is_near_miss({"thread": 7, "guaranteed_at": 30}))
	assert_true(RewardList.is_near_miss({"thread": 70, "guaranteed_at": 75}))
	assert_true(RewardList.is_near_miss({"thread": 24, "guaranteed_at": 30}))
	var list := RewardList.new()
	add_child_autofree(list)
	list.show_entries([{"kind": "thread", "monster_id": "granite_ram", "thread": 70,
			"guaranteed_at": 75}])
	list.finish()
	var bars := list.find_children("*", "ProgressBar", true, false)
	assert_eq(bars.size(), 1)
	assert_eq([(bars[0] as ProgressBar).value, (bars[0] as ProgressBar).max_value], [70.0, 75.0])
	var gold := list.find_children("*", "Label", true, false).filter(func(label: Label) -> bool:
		return label.text == "Fil 70/75")
	assert_eq((gold[0] as Label).get_theme_color(&"font_color"), UiPalette.GOLD)
