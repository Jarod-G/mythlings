extends GutTest
## E10-18: the Storyteller profile, from the avatar on Home.

const MAIN := "res://scenes/main.tscn"
const DIR := "user://test_profile_screen"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite"]

var _main: Control
var _profile: PlayerProfile
var _state: PlayerState


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 5, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": 0, "col": i})
	data["well"]["floor"] = 7
	_state = PlayerState.from_dict(data)
	_profile = PlayerProfile.new(PseudoRules.load_from(DataLoader.new()), DIR + "/profile.json")
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.profile = _profile
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


func after_all() -> void:
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR)


func _open() -> ProfileScreen:
	_main.get_home().get_profile_button().pressed.emit()
	await wait_process_frames(2)
	return _main.get_profile_screen()


func test_it_shows_the_progress_and_the_team_snapshot() -> void:
	var screen: ProfileScreen = await _open()
	assert_true(screen.visible)
	var text := screen.get_summary_text()
	for part: String in ["Rang", "XP 0 / ", "Monstres : 2 / 36", "Puits : 7", "0 / 240",
			"Jours de jeu : ", "Titan, record : 0", "à l'instant"]:
		assert_string_contains(text, part)
	assert_eq(screen.get_team_size(), 2)
	assert_eq(_state.get_profile_snapshot()["taken_at"], NOW)


func test_a_chosen_avatar_shows_here_and_on_home() -> void:
	var screen: ProfileScreen = await _open()
	assert_true(screen.get_avatar_button(0).button_pressed)
	screen.get_avatar_button(2).pressed.emit()
	assert_eq(_profile.avatar(), 2)
	assert_true(screen.get_avatar_button(2).button_pressed)
	assert_false(screen.get_avatar_button(0).button_pressed)
	assert_eq(_main.get_home().get_profile_button().icon, Avatars.texture(2))
	assert_eq(screen.get_current_avatar().icon, Avatars.texture(2), "the big avatar follows")


func test_close_and_back_leave_it() -> void:
	var screen: ProfileScreen = await _open()
	screen.get_close_button().pressed.emit()
	assert_false(screen.visible)
	await _open()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(screen.visible)
	assert_true(_main.is_home_shown())


func test_it_fits_the_screen() -> void:
	var screen: ProfileScreen = await _open()
	screen.get_pencil_button().pressed.emit()
	await wait_process_frames(2)
	var area := Rect2(_main.global_position, Vector2(360, 640))
	assert_true(area.encloses(screen.get_close_button().get_global_rect()))
	assert_true(area.encloses(screen.get_settings_button().get_global_rect()))
	for index in ProfileScreen.AVATAR_COLUMNS:
		var rect := screen.get_avatar_button(index).get_global_rect()
		assert_true(area.encloses(rect), str(index))
		assert_gte(rect.size.x, 48.0)
	var last := screen.get_avatar_button(screen.get_avatar_count() - 1).get_global_rect()
	assert_gte(last.size.x, 48.0)


func test_the_fullest_profile_holds_without_scrolling() -> void:
	var team := PackedStringArray(["ember_fox", "tide_sprite", "granite_ram", "storm_hare",
			"moss_toad"])
	var data := _state.to_dict()
	for id in team:
		data["monsters"][id] = {"level": 34, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	for rank in [3, 15, 35]:
		data["storyteller"]["rank"] = rank
		var state := PlayerState.from_dict(data)
		assert_true(state.add_title("first_week", NOW))
		assert_true(state.wear_title("first_week", NOW))
		assert_true(state.record_profile_snapshot(team, 10500, NOW))
		var screen: ProfileScreen = await _open()
		var progress := {"owned": 5, "total": 36, "well_floor": 7, "stars": 0, "max_stars": 240}
		screen.show_profile(state, _profile, progress, 5620, NOW)
		await wait_process_frames(3)
		var body := screen.get_body()
		assert_lte(body.size.y, (body.get_parent() as Control).size.y, "rank %d" % rank)


func test_one_avatar_per_monster_and_the_starters_stay() -> void:
	var screen: ProfileScreen = await _open()
	assert_eq(screen.get_avatar_count(), MonsterCatalog.load_from(DataLoader.new()).ids().size())
	assert_eq(Avatars.monsters().slice(0, 4),
			["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad"])


func test_an_owned_monster_can_be_chosen_and_kept() -> void:
	var screen: ProfileScreen = await _open()
	var index := Avatars.monsters().find("tide_sprite")
	assert_gte(index, 4)
	screen.get_avatar_button(index).pressed.emit()
	assert_eq(_profile.avatar(), index)
	assert_eq(screen.get_locked_text(), "")
	var reloaded := PlayerProfile.new(PseudoRules.load_from(DataLoader.new()), DIR + "/profile.json")
	assert_eq(reloaded.avatar(), index, "survives a reload")


func test_a_monster_not_captured_stays_locked_and_says_what_to_do() -> void:
	var screen: ProfileScreen = await _open()
	var index := Avatars.monsters().find("storm_hare")
	screen.get_avatar_button(index).pressed.emit()
	assert_eq(_profile.avatar(), 0)
	assert_string_contains(screen.get_locked_text(), tr("monster.storm_hare.name"))
	assert_eq(screen.get_avatar_button(index).modulate, ProfileScreen.LOCKED)


func test_the_list_grows_with_captures() -> void:
	var index := Avatars.monsters().find("storm_hare")
	assert_false(Avatars.is_available(_state, index))
	var data := _state.to_dict()
	data["monsters"]["storm_hare"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	assert_true(Avatars.is_available(PlayerState.from_dict(data), index))


## E10-65: the name in the Home top bar opens the profile too.
func test_the_name_on_home_opens_it() -> void:
	var tap: Button = _main.get_home().get_name_tap()
	assert_gte(tap.get_global_rect().size.y, HomeScreen.MIN_TOUCH, "#522: a full touch target")
	assert_gte(tap.get_global_rect().position.y, 0.0)
	tap.pressed.emit()
	await wait_process_frames(2)
	assert_true(_main.get_profile_screen().visible)


func test_the_pencil_opens_and_closes_the_avatar_picker() -> void:
	var screen: ProfileScreen = await _open()
	assert_false(screen.is_picker_open())
	screen.get_pencil_button().pressed.emit()
	assert_true(screen.is_picker_open())
	assert_true(screen.get_avatar_button(0).is_visible_in_tree())
	screen.get_current_avatar().pressed.emit()
	assert_false(screen.is_picker_open())


func test_the_gear_opens_the_settings() -> void:
	var screen: ProfileScreen = await _open()
	screen.get_settings_button().pressed.emit()
	assert_false(screen.visible)
	assert_true(_main.get_home().is_settings_open())


## #772: the camp, the identity card, levels under the team, the bar left in sight.
func test_the_team_shows_its_levels_and_the_navigation_bar_stays() -> void:
	var screen: ProfileScreen = await _open()
	var levels := screen.find_children("*", "Label", true, false).filter(
			func(label: Label) -> bool: return label.text == tr("ui.team.level") % 5)
	assert_eq(levels.size(), TEAM.size())
	assert_false(screen.get_make_team_button().visible)
	var fresh := screen.find_children("*", "Label", true, false).filter(
			func(label: Label) -> bool: return label.text == tr("ui.profile.updated_now"))
	assert_false(fresh[0].visible, "a fresh team says nothing of its age")
	assert_lte(screen.get_global_rect().end.y, _main.get_nav_bar().get_global_rect().position.y + 1.0)
	_main.show_tab("home")
	assert_false(screen.visible, "a tab of the bar leaves it")


func test_the_card_and_the_tiles_fit_without_scrolling_sideways() -> void:
	var screen: ProfileScreen = await _open()
	var area := Rect2(_main.global_position, Vector2(360, 640))
	for button: Button in [screen.get_name_button(), screen.get_title_button()]:
		assert_true(area.encloses(button.get_global_rect()), button.text)
		assert_gte(button.size.y, 44.0)


func test_without_a_team_a_button_leads_to_make_one() -> void:
	var data := _state.to_dict()
	data["team"] = []
	data["profile_snapshot"] = {"taken_at": 0, "team": [], "power": 0}
	_main.player = PlayerState.from_dict(data)
	var screen: ProfileScreen = await _open()
	var button := screen.get_make_team_button()
	assert_true(button.visible)
	button.pressed.emit()
	assert_false(screen.visible)


## #780: the camp of the rank, with the next stage named; a new one grows once.
func test_the_camp_grows_with_the_rank() -> void:
	var screen: ProfileScreen = await _open()
	assert_string_ends_with(screen.get_camp_art(), "camp.png")
	var labels := func(text: String) -> bool:
		return screen.find_children("*", "Label", true, false).any(
				func(label: Label) -> bool: return label.visible and label.text.contains(text))
	assert_true(labels.call(tr("ui.camp.next.camp_cabin") % 15))
	screen.hide()
	var data: Dictionary = _main.player.to_dict()
	data["storyteller"]["rank"] = 40
	_main.player = PlayerState.from_dict(data)
	_main.show_profile()
	assert_string_ends_with(screen.get_camp_art(), "camp_tower.png")
	assert_true(screen.is_camp_growing())
	assert_false(labels.call("au rang"), "nothing after the last stage")
	await wait_seconds(2.1)
	assert_false(screen.is_camp_growing())
	screen.hide()
	_main.show_profile()
	assert_false(screen.is_camp_growing(), "once")
