extends GutTest
## E10-68: a monster awakened to the last star has a golden outline on its card and sheet.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _grimoire: GrimoireScreen


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	data["monsters"]["ember_fox"] = {"level": 11, "stars": PlayerState.STARS_MAX,
			"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	data["monsters"]["granite_ram"] = {"level": 1, "stars": 4,
			"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	var main: Control = load(MAIN).instantiate()
	main.player = PlayerState.from_dict(data)
	main.quit_app = func() -> void: pass
	main.clock = func() -> int: return NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(main)
	await wait_process_frames(2)
	main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	_grimoire = main.get_grimoire()
	await wait_process_frames(3)


func test_only_the_max_awakened_card_is_outlined() -> void:
	assert_true(_grimoire.has_max_outline("ember_fox"))
	assert_false(_grimoire.has_max_outline("granite_ram"), "4 stars")
	assert_false(_grimoire.has_max_outline("tide_sprite"), "not owned")


func test_the_sheet_frame_turns_golden() -> void:
	_grimoire.get_cell("ember_fox").pressed.emit()
	assert_true(_grimoire.get_sheet().is_max_awakened())
	assert_eq(_grimoire.get_sheet().get_frame_color(), UiPalette.GLOW)
	_grimoire.get_sheet().hide()
	_grimoire.get_cell("granite_ram").pressed.emit()
	assert_false(_grimoire.get_sheet().is_max_awakened())
	assert_ne(_grimoire.get_sheet().get_frame_color(), UiPalette.GLOW)
