extends GutTest
## Plays the real `main.tscn` as a player does (#906): tabs, taps and buttons, a fixed clock, no
## network, animations skipped. `step` checks every screen after each action.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const SAVE := "user://journey.save"
const PICTURES := "res://tests/journeys/out"
const Agreement := preload("res://tests/journeys/agreement.gd")
## Bugs the journeys found, each with its issue: drop the line with the fix.
const KNOWN: Array[String] = [
	# #919: a saved team keeps old levels.
	"PlacementScreen *placement_slot.gd]: * level shows *",
]

var _main: Control
var _frame: SubViewport
var _agreement := Agreement.new()
var _reduced := false


func before_each() -> void:
	_reduced = Motion.is_reduced()
	Motion._reduced = true
	_erase_save()


func after_each() -> void:
	Motion._reduced = _reduced
	_erase_save()


func _erase_save() -> void:
	var save := GameSave.new(SAVE)
	for path: String in [SAVE, save.backup_path(), save.temp_path(), save.corrupt_path()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Opens the game on the saved file, writing `state` to it first when given.
func open_game(state: PlayerState = null) -> void:
	if state:
		var first := GameSave.new(SAVE)
		first.open(NOW)
		assert_true(first.restore(state))
	# A viewport of the phone's size: full-screen shows measure it.
	_frame = SubViewport.new()
	_frame.size = Vector2i(Agreement.SCREEN)
	_frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autofree(_frame)
	_main = load(MAIN).instantiate()
	_main.save = GameSave.new(SAVE)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	_frame.add_child(_main)
	await step("open the game")


## The app is killed, whatever it was doing.
func quit_game() -> void:
	_main.free()


func state() -> PlayerState:
	return _main.player


func step(name: String) -> void:
	await wait_process_frames(3)
	if _main.get_dialogue().visible:
		_main.get_dialogue().skip()
		await wait_process_frames(2)
	var found := PackedStringArray()
	for problem in _agreement.problems(_main, state()):
		if not KNOWN.any(func(known: String) -> bool: return problem.match(known)):
			found.append(problem)
	if not found.is_empty():
		_picture(name)
	assert_eq("\n".join(found), "", "after \"%s\"" % name)


## A tap on a button the player can see and use.
func press(button: BaseButton, name: String) -> void:
	assert_true(button != null and button.is_visible_in_tree() and not button.disabled,
			"\"%s\": the button can be tapped" % name)
	if button is LongPressButton:
		(button as LongPressButton).long_pressed.emit()
		button.button_up.emit()
	else:
		button.pressed.emit()
	await step(name)


func tab(id: String) -> void:
	await press(_main.get_nav_bar().get_tab_button(id), "tab " + id)


func back(name := "back") -> void:
	_main.go_back()
	await step(name)


## Taps through the awakening or forge show of `panel`.
func tap_show(panel: Node, name: String) -> void:
	var show: ProgressionShow = panel.progression_show()
	for i in 3:
		if show.is_playing():
			show.skip()
			await wait_process_frames(2)
	await step("tap through " + name)


## The sheet of an owned monster, from the Grimoire grid.
func open_monster(id: String) -> MonsterScreen:
	await tab("grimoire")
	await press(_main.get_grimoire().get_cell(id), "card " + id)
	return _main.get_grimoire().get_upgrade_screen()


## Confirms the placement, skips the fight and goes home from its result screen.
func fight() -> void:
	await press(_main.get_placement().get_confirm_button(), "fight")
	assert_not_null(_main.get_fight(), "a fight starts")
	_main.get_fight().get_replay().skip_to_result()
	var result: ResultScreen = _main.get_fight().get_result_screen()
	await wait_until(func() -> bool: return result.visible, 10.0)
	await step("fight result")
	await press(result.get_home_button(), "go home")


func _picture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PICTURES))
	_frame.get_texture().get_image().save_png("%s/%s.png" % [PICTURES, name.validate_filename()])
