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
	for header in sheet.find_children("*", "SectionHeader", true, false):
		titles.append((header as SectionHeader).get_title())
	assert_eq(titles, ["Son", "Affichage", "Compte"] as Array[String])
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
	assert_string_contains(_home.get_version_text(), "2026-12-03")
	assert_string_contains(_home.get_version_text(), str(ProjectSettings.get_setting("application/config/version")))
