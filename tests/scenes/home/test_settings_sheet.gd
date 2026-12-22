extends GutTest
## E10-65: the settings sheet: sections, volume sliders that persist, account entries, version.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const PATH := "user://test_settings_sheet.cfg"

var _main: Control
var _home: HomeScreen


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.new_game(NOW)
	_main.notes_read = PatchNotesRead.new(PATH)
	_main.build_date = "2026-12-03"
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)
	_home = _main.get_home()
	_home.get_settings_button().pressed.emit()
	await wait_process_frames(2)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func test_it_is_a_full_sheet_with_three_sections() -> void:
	var sheet: Control = _home.get_node("%Settings")
	assert_true(sheet.visible)
	var titles: Array[String] = []
	for title: Label in get_tree().get_nodes_in_group(SettingsCard.TITLE_GROUP):
		if sheet.is_ancestor_of(title):
			titles.append(title.text)
	assert_eq(titles, ["Son", "Jeu", "Compte"] as Array[String])
	var area := Rect2(_main.global_position, Vector2(360, 640))
	assert_true(area.encloses(_home.get_node("%CloseButton").get_global_rect()))
	assert_gte(_home.get_node("%CloseButton").size.y, 48.0)


func test_the_switches_come_with_volume_sliders_that_persist() -> void:
	var toggles: AudioToggles = _home.get_node("%AudioToggles")
	assert_not_null(toggles.get_slider("sound"))
	assert_not_null(toggles.get_slider("music"))
	assert_eq(toggles.get_slider("music").value, 100.0, "full by default")
	assert_gte(toggles.get_slider("music").size.y, 48.0, "a touch target")
	assert_gte(toggles.get_slider("sound").size.y, 48.0)
	toggles.get_slider("music").value = 40
	toggles.get_slider("sound").value = 70
	var read := AudioSettings.new()
	read.load_settings()
	assert_eq(read.music_volume, 40)
	assert_eq(read.sound_volume, 70)
	toggles.get_slider("music").value = 100
	toggles.get_slider("sound").value = 100


func test_display_and_account_entries_are_there() -> void:
	assert_eq(_home.get_news_button().text, "Nouveautés")
	assert_eq(_home.get_prologue_button().text, "Revoir le prologue")
	assert_eq(_home.get_credits_button().text, "Crédits")
	assert_true(_home.get_news_button().is_visible_in_tree())


func test_news_closes_the_sheet_and_opens_the_letter() -> void:
	_home.get_news_button().pressed.emit()
	assert_false(_home.is_settings_open())
	assert_not_null(_main.get_letter())
	assert_true(_main.get_letter().visible)


func test_the_prologue_closes_the_sheet() -> void:
	watch_signals(_home)
	_home.get_prologue_button().pressed.emit()
	assert_signal_emitted(_home, "prologue_requested")
	assert_false(_home.is_settings_open())


func test_the_credits_name_the_sources() -> void:
	_home.get_credits_button().pressed.emit()
	assert_true(InfoTooltip.is_open())
	InfoTooltip.close_open()
	for name in ["Kenney", "ElevenLabs", "Mistling Studio", "OFL", "Alagard", "Hewett Tsoi", "PixelLab"]:
		assert_string_contains(tr("ui.settings.credits_text"), name)


func test_the_version_and_build_day_are_shown() -> void:
	_home.set_build_info({"version": "0.2.0", "code": 1036}, "2026-12-22")
	assert_eq(_home.get_version_text(), "Version 0.2.0 (1036) · 2026-12-22")
	_home.set_build_info({}, "")
	assert_eq(_home.get_version_text(), "Version de développement · sans mise à jour automatique")


func test_the_letter_shows_the_number_of_the_build() -> void:
	var letter := LetterPopup.new()
	letter.set_version("0.2.0")
	add_child_autofree(letter)
	assert_eq(letter.get_version_text(), "Version 0.2.0")


func test_the_fight_speed_default_is_saved_for_the_next_fight() -> void:
	var row := _home.get_speed_row()
	row.store = FightSpeed.new(PATH)
	row.refresh()
	assert_eq(row.get_speed(), CombatReplay.SPEEDS[0])
	row.get_button(3).pressed.emit()
	assert_eq(FightSpeed.new(PATH).load_speed(CombatReplay.SPEEDS), 3)
	FightSpeed.new(PATH).save_speed(1)
	_home.close_settings()
	_home.get_settings_button().pressed.emit()
	assert_eq(row.get_speed(), 1, "follows a change made in a fight")


func test_the_player_id_shows_short_and_copies_whole() -> void:
	var row := _home.get_id_row()
	assert_false(row.visible, "no account yet")
	row.id_source = func() -> String: return "a1b2c3d4-e5f6-7890-abcd-ef0123456789"
	_home.close_settings()
	_home.get_settings_button().pressed.emit()
	assert_true(row.visible)
	assert_eq(row.get_text(), "Identifiant : A1B2C3D4")
	row.get_copy_button().pressed.emit()
	assert_eq(row.get_copy_button().text, tr("ui.settings.copy_id"), "the button stays")
	var toasts := get_tree().get_nodes_in_group(Toast.GROUP)
	assert_eq(toasts.size(), 1)
	assert_eq((toasts[0] as Toast).get_text(), tr("ui.toast.id_copied"))
