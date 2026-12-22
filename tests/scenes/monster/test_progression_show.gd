extends GutTest
## E10-68: the forge and awakening shows. Display only: they tell what the core decided.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const ID := "ember_fox"

var _show: ProgressionShow


func before_each() -> void:
	Motion.set_reduced(false)
	_show = ProgressionShow.new()
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_show)
	await wait_process_frames(2)


func after_each() -> void:
	Motion.set_reduced(false)


func test_the_forge_hits_three_times_then_shows_the_result_and_ends() -> void:
	watch_signals(_show)
	_show.play_forge("atk", "ATQ +12 %", "ATQ +8 %")
	assert_true(_show.is_playing())
	assert_eq(_show.get_card_text(), "", "the card waits for the third hit")
	await wait_seconds(ProgressionShow.HITS * ProgressionShow.HIT_SECONDS + 0.4)
	assert_eq(_show.get_card_text(), "ATQ +12 %")
	_show.skip()
	assert_false(_show.is_playing())
	assert_signal_emitted(_show, "finished")


func test_a_tap_skips_the_forge() -> void:
	_show.play_forge("hp", "PV +5 %")
	_show.skip()
	assert_false(_show.is_playing())
	assert_false(_show.visible)


func test_reduced_motion_shows_the_card_at_once() -> void:
	Motion.set_reduced(true)
	_show.play_forge("def", "DÉF +3 %")
	assert_eq(_show.get_card_text(), "DÉF +3 %")
	_show.skip()


func test_a_star_shows_the_row_and_the_gain() -> void:
	_show.play_awaken(ID, "flame", 3, 5, "PV +5 %")
	assert_eq(_show.get_star_icons().size(), 5)
	assert_eq(_show.get_filled_stars(), 3)
	for icon in _show.get_star_icons():
		assert_not_null(icon.texture)
	assert_eq(_show.get_banner_text(), "", "no banner before the last star")
	_show.skip()


func test_the_last_star_adds_the_max_banner() -> void:
	_show.play_awaken(ID, "flame", 5, 5, "PV +5 %")
	assert_eq(_show.get_filled_stars(), 5)
	assert_eq(_show.get_banner_text(), "Éveil maximal !")
	_show.skip()
	assert_eq(_show.get_banner_text(), "")


func test_awakening_on_the_sheet_plays_the_show_with_the_core_result() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	data["currencies"]["essences"]["flame"] = 100000
	data["currencies"]["gold"] = 100000
	data["fragments"] = {ID: 1000}
	data["monsters"][ID] = {"level": 30, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	var state := PlayerState.from_dict(data)
	var main: Control = load(MAIN).instantiate()
	main.player = state
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(main)
	main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	var grimoire: GrimoireScreen = main.get_grimoire()
	grimoire.get_cell(ID).pressed.emit()
	grimoire.get_sheet().get_tab_button("stats").pressed.emit()
	await wait_process_frames(3)
	var screen: MonsterScreen = grimoire.get_upgrade_screen()
	screen.awaken()
	assert_eq(state.get_monster(ID)["stars"], 1)
	var show := screen.progression_show()
	assert_true(show.is_playing())
	assert_eq(show.get_star_icons().size(), PlayerState.STARS_MAX)
	assert_eq(show.get_filled_stars(), 1)
	show.skip()
