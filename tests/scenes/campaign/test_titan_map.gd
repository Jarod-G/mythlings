extends GutTest
## #899: the region Titan on the map, with what it brings.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _screen: CampaignScreen


## Opens the map for a player who won the `won` first levels, with a full team.
func _open(won := 0) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	var ids := Campaign.load_from(DataLoader.new()).level_ids()
	for i in won:
		data["campaign"]["stars"][ids[i]] = 2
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


func _tap(id: String) -> void:
	_screen.get_cell(id).pressed.emit()


func test_a_closed_titan_is_dark_with_its_plate() -> void:
	await _open(16)
	var cell := _screen.get_cell("dunes_20")
	assert_true(cell.titan)
	assert_true(cell.is_darkened())
	assert_false(cell.has_crown())
	assert_eq(cell.get_plate().get_text(), tr("ui.titan_map.plate") % 5)
	var plate := cell.get_plate().get_global_rect()
	assert_lte(plate.end.x, _main.global_position.x + 360.0, "the plate holds on the screen")
	assert_false(plate.intersects(_screen.get_cell("dunes_19").get_global_rect()), "clear of 19")


func test_the_panel_tells_what_it_brings_and_starts_the_next_level() -> void:
	await _open(16)
	_tap("dunes_20")
	var panel := _screen.get_titan_panel()
	assert_true(panel.visible)
	var text := panel.get_text()
	assert_string_contains(text, tr("monster.cinder_titan.name"))
	var leveling := Leveling.load_from(DataLoader.new())
	assert_string_contains(text, tr("ui.titan_map.cap") % [leveling.cap_for(_main.player, 0),
			leveling.titan_cap(1)])
	assert_string_contains(text, tr("ui.titan_map.left") % 3)
	assert_eq(panel.get_fight_button().text, tr("ui.campaign.level") % 17)
	watch_signals(_screen)
	panel.get_fight_button().pressed.emit()
	assert_false(panel.visible)
	if _main.player.get_team().size() == CombatLogValidator.PLAYER_TEAM_SIZE:
		assert_signal_emitted_with_parameters(_screen, "fight_requested", ["dunes_17"])
	else:
		assert_eq(_screen.get_level_panel().get_level_id(), "dunes_17")


func test_an_open_titan_shows_its_colours_and_is_fought() -> void:
	await _open(19)
	assert_false(_screen.get_cell("dunes_20").is_darkened())
	_tap("dunes_20")
	assert_eq(_screen.get_titan_panel().get_fight_button().text, tr("ui.titan_map.fight"))
	assert_true(_screen.back())
	assert_false(_screen.get_titan_panel().visible)


func test_a_beaten_titan_wears_a_crown_and_opens_its_level() -> void:
	await _open(20)
	_screen.show_region("amber_dunes")
	var cell := _screen.get_cell("dunes_20")
	assert_true(cell.has_crown())
	assert_eq(cell.get_plate().get_text(), "")
	_tap("dunes_20")
	assert_false(_screen.get_titan_panel().visible)
	assert_true(_screen.get_level_panel().visible)


func test_the_chooser_marks_only_regions_whose_titan_would_help() -> void:
	await _open(20)
	var chooser := _screen.get_region_chooser()
	assert_eq(chooser.get_titan_plate("amber_dunes").get_text(), "")
	assert_eq(chooser.get_titan_plate("deep_archipelago").get_text(),
			tr("ui.titan_map.plate") % 5)
	assert_eq(chooser.get_titan_plate("granite_forges").get_text(), "")
