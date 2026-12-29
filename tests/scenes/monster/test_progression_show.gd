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


const INFO := {"name": "Renard", "before": {"hp": 100, "atk": 10, "def": 10, "spd": 10},
		"after": {"hp": 105, "atk": 11, "def": 11, "spd": 10}, "next_cost": "Étoile suivante : 40"}


func _lit() -> int:
	return _show.get_awaken().get_star_icons().filter(
			func(icon: TextureRect) -> bool: return icon.modulate == Color.WHITE).size()


func test_a_tap_goes_to_the_result_then_closes() -> void:
	watch_signals(_show)
	_show.play_awaken(ID, "flame", 3, 5, INFO)
	assert_false(_show.get_awaken().is_showing_result(), "the animation first")
	_show.skip()
	assert_true(_show.is_playing(), "the result stays")
	assert_true(_show.get_awaken().is_showing_result())
	assert_eq(_show.get_awaken().get_star_icons().size(), 5)
	assert_eq(_lit(), 3)
	assert_eq(_show.get_awaken().get_title(), "Renard s'éveille !")
	assert_eq(_show.get_awaken().get_stat_texts("hp"), PackedStringArray(["100", "105"]))
	assert_string_contains(_show.get_awaken().get_next_text(), "40")
	_show.get_awaken().get_continue_button().pressed.emit()
	assert_false(_show.is_playing())
	assert_signal_emitted(_show, "finished")


func test_the_animation_ends_on_the_result() -> void:
	_show.play_awaken(ID, "flame", 2, 5, INFO)
	await wait_seconds(4.6)
	assert_true(_show.get_awaken().is_showing_result())
	assert_eq(_lit(), 2)
	_show.skip()


func test_reduced_motion_goes_straight_to_the_result() -> void:
	Motion.set_reduced(true)
	_show.play_awaken(ID, "flame", 1, 5, INFO)
	assert_true(_show.get_awaken().is_showing_result())
	assert_eq(_lit(), 1)
	_show.skip()


func test_the_last_star_says_the_awakening_is_complete() -> void:
	_show.play_awaken(ID, "flame", 5, 5, INFO)
	_show.skip()
	assert_eq(_lit(), 5)
	assert_eq(_show.get_awaken().get_title(), "Forme éveillée !")
	_show.skip()
	assert_false(_show.is_playing())


func test_the_result_fits_the_screen() -> void:
	Motion.set_reduced(true)
	_show.play_awaken(ID, "flame", 1, 5, INFO)
	await wait_process_frames(3)
	var button := _show.get_awaken().get_continue_button()
	assert_gte(button.size.y, 48.0)
	assert_lte(button.get_global_rect().end.y, _show.get_global_rect().end.y)
	_show.skip()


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
	show.skip()
	var awaken := show.get_awaken()
	assert_eq(awaken.get_star_icons().size(), PlayerState.STARS_MAX)
	assert_eq(awaken.get_title(), "Renard de Braise s'éveille !")
	var stats := awaken.get_stat_texts("hp")
	assert_ne(stats[0], stats[1], "the new bonus shows")
	show.skip()


func test_notices_wait_until_the_awakening_is_closed() -> void:
	var host: Control = add_child_autofree(Control.new())
	var early := Toast.show_on(host, "avant", "reward")
	Toast.hold(get_tree())
	assert_false(early.visible)
	var during := Toast.show_on(host, "pendant", "reward")
	assert_false(during.visible)
	Toast.release(get_tree())
	assert_true(early.visible, "one at a time, the oldest first")
	assert_false(during.visible)


func test_the_awakening_has_its_own_sounds() -> void:
	for cue: StringName in [&"awaken_rise", &"awaken_burst", &"awaken_star"]:
		assert_true(ResourceLoader.exists(AudioCues.SFX[cue]), String(cue))
