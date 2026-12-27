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


## #807: the picture of a region in the Mist is never there, its condition is.
func test_a_region_in_the_mist_shows_the_fog_and_the_way_back() -> void:
	await _open(3)
	_screen.show_region("deep_archipelago")
	assert_true(_screen.get_mist().visible)
	assert_eq(_screen.get_map_art(), "", "not even loaded")
	assert_eq(_screen.get_shown_level_ids().size(), 0)
	assert_string_starts_with(_screen.get_mist().get_text(), "Battez le Gardien des Dunes")
	assert_eq(_screen.get_mist().get_level_text(), "Niveau 4 / 20")
	_screen.show_region("forest_lanterns")
	assert_string_starts_with(_screen.get_mist().get_text(), "La Brume garde ses secrets")
	_screen.get_mist().get_back_button().pressed.emit()
	assert_false(_screen.get_mist().visible)
	assert_string_ends_with(_screen.get_map_art(), "map_dunes.png")


func test_android_back_leaves_the_mist_then_the_map() -> void:
	await _open(3)
	_screen.show_region("deep_archipelago")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_screen.get_mist().visible)
	assert_true(_screen.visible)
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_main.is_home_shown())


## #807: once, over the map of the region reached; a player further sees none.
func test_the_mist_lifts_once_from_a_region_reached() -> void:
	var path := "user://test_reveals.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var reveals := RegionReveals.new(path)
	reveals.start(PackedStringArray(["amber_dunes"]))
	await _open(20)
	_screen.reveals = reveals
	_screen.hide()
	_screen.show()
	var reveal := _screen.get_reveal()
	assert_true(reveal.visible)
	assert_false(_screen.get_region_title_button().is_visible_in_tree(), "the map takes it all")
	assert_eq(reveal.get_region_name(), "Archipel Profond")
	assert_string_contains(reveal.get_line(), "cette mer")
	assert_string_ends_with(_screen.get_map_art(), "map_isles.png")
	reveal.skip()
	assert_false(reveal.is_opening())
	reveal.get_explore_button().pressed.emit()
	assert_false(reveal.visible)
	assert_true(_screen.get_region_title_button().is_visible_in_tree())
	assert_true(_screen.get_play_button().is_visible_in_tree())
	assert_true("deep_archipelago" in reveals.seen())
	_screen.hide()
	_screen.show()
	assert_false(reveal.visible, "only once")
	reveals.start(PackedStringArray())
	assert_eq(reveals.seen().size(), 2, "the first record stays")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_the_region_shown_is_named_with_its_stars() -> void:
	await _open(3, 2)
	assert_eq(_screen.get_region_title(), "Dunes d'Ambre · Étoiles 6 / 60")
	assert_string_ends_with(_screen.get_map_art(), "map_dunes.png")
	_screen.show_region("deep_archipelago")
	assert_eq(_screen.get_region_title(), "? ? ? · Étoiles 0 / 60", "still in the Mist (#808)")
	assert_eq(_screen.get_map_art(), "")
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
	var chooser := _screen.get_region_chooser()
	assert_string_contains(chooser.get_card_text("amber_dunes"), "0 / 20 niveaux")
	assert_string_contains(chooser.get_card_text("deep_archipelago"), "Battez le Gardien des Dunes")
	assert_string_contains(chooser.get_card_text("forest_lanterns"), "La Brume garde ses secrets")
	_screen.get_region_button("deep_archipelago").pressed.emit()
	assert_false(_screen.is_choosing_region())
	assert_true(_screen.get_mist().visible)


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
	assert_true(_screen.has_name_dot())
	assert_true(_screen.get_region_chooser().has_chest_dot("amber_dunes"))
	var scales: int = _main.player.get_currency("scales")
	ready.pressed.emit()
	assert_eq(_main.player.get_currency("scales"), scales + 20)
	assert_true(bar.is_checked(20))
	assert_false(_screen.has_name_dot())
	assert_false(_screen.get_region_chooser().has_chest_dot("amber_dunes"))
	ready.pressed.emit()
	assert_eq(_main.player.get_currency("scales"), scales + 20)
	InfoTooltip.close_open()


func test_the_storyteller_is_small_and_covers_no_level() -> void:
	await _open(79)
	var conteur := _screen.get_conteur()
	assert_eq(conteur.size, Vector2(48, 48))
	assert_eq(conteur.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	for region: String in _screen.get_region_ids():
		_screen.show_region(region)
		await wait_process_frames(2)
		var ids := _screen.get_shown_level_ids()
		var path := _screen.get_cell(ids[0]).get_parent() as Control
		for i in ids.size():
			var him := Rect2(_screen._spot(i), conteur.size)
			assert_gte(him.position.x, 0.0, ids[i])
			assert_lte(him.end.x, path.size.x, ids[i])
			for id: String in ids:
				var cell := _screen.get_cell(id)
				assert_false(him.intersects(Rect2(cell.position, cell.size)),
						"beside %s, clear of %s" % [ids[i], id])
				var plate := cell.get_plate()
				if plate != null and plate.visible:
					assert_false(him.intersects(Rect2(cell.position + plate.position, plate.size)),
							"beside %s, clear of the plate of %s" % [ids[i], id])
