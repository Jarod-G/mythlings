extends GutTest
## E11-3: every menu has the same header, margins and place for its primary button.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 10
	data["campaign"]["stars"]["dunes_20"] = 1
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 5, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


## The header of `screen`: on top, a title centred on the screen, between two 48 px sides.
func _check_header(screen: Control, label: String) -> HBoxContainer:
	var headers := screen.find_children(ScreenTemplate.HEADER_NAME, "HBoxContainer", true, false).filter(
			func(row: Control) -> bool: return row.is_visible_in_tree())
	assert_eq(headers.size(), 1, label)
	if headers.is_empty():
		return null
	var header: HBoxContainer = headers[0]
	assert_eq(header.get_index(), 0, label)
	assert_eq(header.get_child_count(), 3, label)
	var title: Control = header.get_child(1)
	assert_gte(title.size.y, 20.0, label + " title shows")
	assert_almost_eq(title.get_global_rect().get_center().x,
			_main.get_global_rect().get_center().x, 1.0, label)
	for side: int in [0, 2]:
		var rect: Rect2 = header.get_child(side).get_global_rect()
		assert_eq(rect.size.x, ScreenTemplate.SIDE.x, label)
		assert_true(_main.get_global_rect().encloses(rect), label)
	return header


func _check_margins(screen: Control, label: String) -> void:
	var header := _check_header(screen, label)
	if header == null:
		return
	var rect := header.get_global_rect()
	assert_almost_eq(rect.position.x - screen.global_position.x, ScreenTemplate.MARGIN, 0.5, label)
	assert_almost_eq(rect.position.y - screen.global_position.y, ScreenTemplate.MARGIN, 0.5, label)
	assert_almost_eq(screen.get_global_rect().end.x - rect.end.x, ScreenTemplate.MARGIN, 0.5,
			label)


func _check_primary(button: Button, label: String) -> void:
	var nav: float = _main.get_nav_bar().get_global_rect().position.y
	var end := button.get_global_rect().end.y
	assert_eq(button.theme_type_variation, &"PrimaryButton", label)
	assert_between(nav - end, 0.0, 16.0, label + " just above the bar")


func test_the_tabs_share_the_template() -> void:
	for tab: String in ["team", "grimoire", "well", "events", "shop"]:
		_main.show_tab(tab)
		await wait_process_frames(3)
		var screen: Control = {"team": _main._team, "grimoire": _main.get_grimoire(),
				"well": _main.get_well(), "events": _main.get_boss_hub(), "shop": _main.get_market()}[tab]
		_check_margins(screen, tab)
	_main.show_tab("well")
	await wait_process_frames(3)
	_check_primary(_main.get_well().get_fight_button(), "well")


func test_the_boss_screens_have_a_back_button_and_their_fight_last() -> void:
	for boss: String in ["echo", "titan"]:
		_main.show_tab(boss)
		await wait_process_frames(3)
		var screen: BossScreen = _main.get_boss()
		_check_margins(screen, boss)
		_check_primary(screen.get_fight_button(boss), boss)
		screen.get_back_button().pressed.emit()
		assert_true(_main.get_boss_hub().visible, boss)
		assert_false(screen.visible, boss)


func test_quests_and_leaderboards_go_back_from_the_header() -> void:
	_main.show_dailies()
	await wait_process_frames(3)
	var dailies: Control = _main._dailies
	_check_margins(dailies, "quests")
	var header := _check_header(dailies, "quests")
	assert_eq((header.get_child(0) as Button).text, ScreenTemplate.BACK_TEXT)
	(header.get_child(0) as Button).pressed.emit()
	assert_true(_main.is_home_shown())
	_main.show_leaderboard("well", "well")
	await wait_process_frames(3)
	var board: LeaderboardScreen = _main.get_leaderboard()
	_check_margins(board, "leaderboard")
	assert_eq(board.get_back_button().get_parent().get_index(), 0)


func test_the_windows_over_home_close_from_the_header() -> void:
	var home: HomeScreen = _main.get_home()
	home.get_settings_button().pressed.emit()
	await wait_process_frames(3)
	_check_header(home, "settings")
	assert_eq(home.get_close_button().get_parent().name, StringName(ScreenTemplate.HEADER_NAME))
	home.get_close_button().pressed.emit()
	assert_false(home.is_settings_open())
	_main.show_profile()
	await wait_process_frames(3)
	var profile: ProfileScreen = _main.get_profile_screen()
	_check_header(profile, "profile")
	profile.get_close_button().pressed.emit()
	assert_false(profile.visible)
	_main.show_book()
	await wait_process_frames(3)
	var book: BookScreen = _main.get_book()
	_check_header(book, "book")
	book.get_back_button().pressed.emit()
	assert_false(book.visible)


func test_the_monster_sheet_has_the_header_too() -> void:
	_main.show_tab("grimoire")
	_main.get_grimoire().open_sheet(TEAM[0])
	await wait_process_frames(3)
	var sheet: MonsterSheet = _main.get_grimoire().get_sheet()
	_check_header(sheet, "sheet")
	assert_eq(sheet.get_info_button().size, ScreenTemplate.SIDE, "round")
	assert_eq(sheet.get_close_button().get_parent().name, StringName(ScreenTemplate.HEADER_NAME))
