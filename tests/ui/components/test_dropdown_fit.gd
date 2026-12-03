extends GutTest
## E10-59: a dropdown button shows every one of its choices whole at 360 px.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func before_each() -> void:
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.new_game(NOW)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


## The width `text` needs in a button like `button`, measured on a copy that is never clipped.
func _needed(button: OptionButton, text: String) -> float:
	var probe := OptionButton.new()
	probe.theme_type_variation = button.theme_type_variation
	probe.clip_text = false
	probe.fit_to_longest_item = false
	probe.add_item(text)
	_main.add_child(probe)
	var width := probe.get_combined_minimum_size().x
	probe.queue_free()
	return width


func _assert_fits(button: OptionButton, name: String) -> void:
	assert_gt(button.item_count, 1, name)
	for i in button.item_count:
		var text := button.get_item_text(i)
		assert_lte(_needed(button, text), button.size.x, "%s: \"%s\" fits" % [name, text])


func test_the_grimoire_filters_show_their_longest_choice_whole() -> void:
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	await wait_process_frames(3)
	var grimoire: GrimoireScreen = _main.get_grimoire()
	for filter: OptionButton in grimoire.find_children("*", "OptionButton", true, false):
		_assert_fits(filter, "grimoire")


func test_the_team_sort_and_filter_show_their_choices_whole() -> void:
	_main.get_nav_bar().get_tab_button("team").pressed.emit()
	await wait_process_frames(3)
	var team: TeamScreen = _main.get_team_screen()
	_assert_fits(team.get_sort_button(), "team sort")
	_assert_fits(team.get_filter_button(), "team filter")
