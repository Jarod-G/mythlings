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
			assert_lt(rect.end.y, _rect(ids[i - 1]).position.y, "%s above the one before" % ids[i])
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
	assert_eq(_screen.get_backdrop().get_place(), "amber_dunes")
	_screen.show_region("deep_archipelago")
	assert_eq(_screen.get_region_title(), "? ? ? · Étoiles 0 / 60", "still in the Mist (#808)")
	assert_eq(_screen.get_backdrop().get_place(), "deep_archipelago")
	assert_eq(_screen.get_notice_text(), "")


func test_the_core_gives_the_level_before() -> void:
	var campaign := Campaign.load_from(DataLoader.new())
	assert_eq(campaign.previous_level("dunes_01"), "")
	assert_eq(campaign.previous_level("dunes_02"), "dunes_01")
	assert_eq(campaign.previous_level("archipelago_01"), "dunes_20")
	assert_eq(campaign.previous_level("nowhere"), "")
