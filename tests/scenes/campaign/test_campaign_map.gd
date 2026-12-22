extends GutTest
## E11-7: the campaign map as a path of level nodes, bottom to top.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _screen: CampaignScreen


## Opens the map for a player who won the `won` first levels with `stars` each.
func _open(won := 0, stars := 2) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	var ids := Campaign.load_from(DataLoader.new()).level_ids()
	for i in won:
		data["campaign"]["stars"][ids[i]] = stars
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.show_campaign()
	_screen = _main.get_campaign()
	await wait_process_frames(4)


func _rect(id: String) -> Rect2:
	return _screen.get_cell(id).get_global_rect()


func test_the_levels_climb_a_winding_path() -> void:
	await _open()
	var ids := _screen.get_shown_level_ids()
	var columns := {}
	for i in ids.size():
		var rect := _rect(ids[i])
		assert_gte(rect.size.x, 48.0, ids[i])
		assert_gte(rect.size.y, 48.0, ids[i])
		assert_gte(rect.position.x, _main.global_position.x, ids[i])
		assert_lte(rect.end.x, _main.global_position.x + 360.0, ids[i])
		columns[roundi(rect.position.x)] = true
		if i > 0:
			var before := _rect(ids[i - 1])
			assert_lt(rect.get_center().y, before.get_center().y, "%s above the one before" % ids[i])
			assert_false(rect.intersects(before), "%s clear of the one before" % ids[i])
	assert_gt(columns.size(), 3, "the path winds")


func test_only_the_current_level_is_highlighted() -> void:
	await _open(10)
	for id: String in _screen.get_shown_level_ids():
		assert_eq(_screen.get_cell(id).is_current(), id == "dunes_11", id)


func test_it_opens_centred_on_the_current_level() -> void:
	await _open(10)
	var view := _screen.get_scroll().get_global_rect()
	assert_almost_eq(_rect("dunes_11").get_center().y, view.get_center().y, LevelPath.ROW / 2.0)


func test_the_first_level_shows_at_the_start() -> void:
	await _open()
	assert_true(_screen.get_scroll().get_global_rect().encloses(_rect("dunes_01")))


func test_a_locked_node_tells_its_condition() -> void:
	await _open(1)
	var cell := _screen.get_cell("dunes_04")
	assert_true(cell.locked)
	cell.pressed.emit()
	assert_false(_screen.get_level_panel().visible)
	assert_eq(_screen.get_notice_text(), "Terminez le niveau 3 pour ouvrir ce niveau.")
	_screen.get_cell("dunes_02").pressed.emit()
	assert_true(_screen.get_level_panel().visible)
	assert_eq(_screen.get_notice_text(), "")


func test_the_first_level_of_a_region_names_the_region_before() -> void:
	await _open()
	_screen.show_region("deep_archipelago")
	_screen.get_cell("archipelago_01").pressed.emit()
	assert_eq(_screen.get_notice_text(),
			"Terminez le niveau 20 de Dunes d'Ambre pour ouvrir ce niveau.")


func test_the_region_shown_is_named_with_its_stars() -> void:
	await _open(3, 2)
	assert_eq(_screen.get_region_title(), "Dunes d'Ambre · Étoiles 6 / 60")
	assert_string_ends_with(_screen.get_map_art(), "map_dunes.png")
	_screen.show_region("deep_archipelago")
	assert_eq(_screen.get_region_title(), "? ? ? · Étoiles 0 / 60", "still in the Mist (#808)")
	assert_string_ends_with(_screen.get_map_art(), "map_isles.png")
	assert_eq(_screen.get_notice_text(), "")


func test_the_core_gives_the_level_before() -> void:
	var campaign := Campaign.load_from(DataLoader.new())
	assert_eq(campaign.previous_level("dunes_01"), "")
	assert_eq(campaign.previous_level("dunes_02"), "dunes_01")
	assert_eq(campaign.previous_level("archipelago_01"), "dunes_20")
	assert_eq(campaign.previous_level("nowhere"), "")


## #805: the bar plays the level to play; a Guardian shows its monster.
func test_the_bar_plays_the_chosen_level() -> void:
	await _open(3)
	assert_eq(_screen.get_bar_text().get_slice(" · ", 0), "Niveau 4")
	watch_signals(_screen)
	_screen.get_bar_button().pressed.emit()
	assert_true(_screen.get_level_panel().visible)
	_screen.close_level()
	assert_not_null(_screen.get_cell("dunes_10").get_guardian_portrait())
	assert_null(_screen.get_cell("dunes_09").get_guardian_portrait())
	_screen.get_play_button().pressed.emit()
	assert_true(_screen.get_level_panel().visible, "the team is not complete: the panel says so")
	_screen.close_level()
	var state: PlayerState = _main.player
	var team: Array[Dictionary] = []
	var ids := MonsterCatalog.load_from(DataLoader.new()).ids()
	var data := state.to_dict()
	for i in CombatLogValidator.PLAYER_TEAM_SIZE:
		data["monsters"][ids[i]] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		team.append({"monster_id": ids[i], "row": floori(i / 3.0), "col": i % 3})
	data["team"] = team
	_screen.show_state(PlayerState.from_dict(data))
	_screen.get_play_button().pressed.emit()
	assert_signal_emitted_with_parameters(_screen, "fight_requested", ["dunes_04"])


func test_the_region_is_chosen_from_its_name() -> void:
	await _open()
	_screen.get_region_title_button().pressed.emit()
	assert_true(_screen.is_choosing_region())
	_screen.get_region_button("deep_archipelago").pressed.emit()
	assert_false(_screen.is_choosing_region())
	assert_string_ends_with(_screen.get_map_art(), "map_isles.png")


func test_the_storyteller_walks_on_after_a_win() -> void:
	await _open(2)
	var conteur := _screen.get_conteur()
	var before := conteur.position
	var data: Dictionary = _main.player.to_dict()
	data["campaign"]["stars"]["dunes_03"] = 3
	_screen.hide()
	_screen.show_state(PlayerState.from_dict(data))
	_screen.show()
	await wait_process_frames(2)
	assert_true(_screen.is_walking())
	_screen.skip_walk()
	assert_false(_screen.is_walking())
	assert_ne(conteur.position, before)



## #806: stars won before count; a chest is opened once, by hand, and Aventure alerts meanwhile.
func test_a_ready_chest_alerts_and_opens_once() -> void:
	await _open(10, 2)
	var bar := _screen.get_chest_bar()
	var ready := bar.get_chest_button(20)
	assert_gte(ready.size.y, 44.0)
	bar.get_chest_button(40).pressed.emit()
	assert_true(InfoTooltip.is_open(), "says what it holds")
	InfoTooltip.close_open()
	assert_false(bar.is_checked(20))
	var scales: int = _main.player.get_currency("scales")
	ready.pressed.emit()
	assert_eq(_main.player.get_currency("scales"), scales + 20)
	assert_true(bar.is_checked(20))
	ready.pressed.emit()
	assert_eq(_main.player.get_currency("scales"), scales + 20)
	InfoTooltip.close_open()
