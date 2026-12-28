extends GutTest
## #975: on a tall screen the island comes down and the landscape reaches the star plate.

const GRIMOIRE := preload("res://scenes/grimoire/grimoire_screen.tscn")


func _sheet(height: float) -> MonsterSheet:
	var state := PlayerState.new_game(1000)
	var data := state.to_dict()
	data["monsters"]["ember_fox"] = PlayerState._new_monster(1000)
	var screen: GrimoireScreen = GRIMOIRE.instantiate()
	add_child_autofree(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = Vector2(360, height)
	screen.setup(DataLoader.new())
	screen.show_state(PlayerState.from_dict(data))
	screen.open_sheet("ember_fox")
	await wait_process_frames(3)
	return screen.get_sheet()


func test_a_tall_screen_centres_the_island() -> void:
	var sheet: MonsterSheet = await _sheet(730)
	assert_gt(sheet.get_stage().position.y, MonsterSheet.STAGE_LIFT)
	assert_eq(sheet.get_landscape_zoom(), MonsterSheet.TALL_LANDSCAPE)


func test_a_short_screen_keeps_the_layout() -> void:
	var sheet: MonsterSheet = await _sheet(500)
	assert_almost_eq(sheet.get_stage().position.y, MonsterSheet.STAGE_LIFT, 8.0)
	assert_eq(sheet.get_landscape_zoom(), 1.0)
