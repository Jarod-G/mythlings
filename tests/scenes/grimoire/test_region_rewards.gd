extends GutTest
## #739: the region view of the Grimoire: a chest on each step, claimed by a tap when ready.

const GRIMOIRE := preload("res://scenes/grimoire/grimoire_screen.tscn")
const REGION := "amber_dunes"
const NOW := 1796083200

var screen: GrimoireScreen
var state: PlayerState


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id in ["ember_fox", "granite_ram", "scarab_ward", "sun_cobra", "storm_hare"]:
		data["monsters"][id] = PlayerState._new_monster(NOW)
	state = PlayerState.from_dict(data)
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	frame.theme = load("res://ui/themes/main_theme.tres")
	add_child_autofree(frame)
	screen = GRIMOIRE.instantiate()
	frame.add_child(screen)
	screen.setup(DataLoader.new())
	screen.clock = func() -> int: return NOW
	screen.show_state(state)
	screen.open_regions()
	await wait_process_frames(3)


func after_each() -> void:
	InfoTooltip.close_open()


func _chest(percent: int) -> Button:
	return screen.get_region_page().get_step_button(REGION, percent)


func test_the_four_regions_fit_on_one_screen() -> void:
	var rewards := GrimoireRewards.load_from(DataLoader.new())
	assert_null(screen.get_region_page().get_step_button("granite_forges", 25), "in the Mist (#808)")
	var data := state.to_dict()
	for id: String in Campaign.load_from(DataLoader.new()).level_ids():
		data["campaign"]["stars"][id] = 1
	screen.show_state(PlayerState.from_dict(data))
	screen.open_regions()
	await wait_process_frames(3)
	for region in rewards.regions():
		for percent in GrimoireRewards.STEPS:
			var rect := screen.get_region_page().get_step_button(region, percent).get_global_rect()
			assert_true(Rect2(0, 0, 360, 640).encloses(rect), "%s %d" % [region, percent])
			assert_gte(rect.size.x, 44.0)
			assert_gte(rect.size.y, 44.0)


func test_a_tap_claims_a_ready_chest_and_describes_the_others() -> void:
	assert_eq(_chest(25).get_meta(&"chest"), RegionRewards.Chest.READY)
	_chest(25).pressed.emit()
	assert_true(GrimoireRewards.is_claimed(state, REGION, 25))
	assert_eq(_chest(25).get_meta(&"chest"), RegionRewards.Chest.CLAIMED)
	assert_false(InfoTooltip.is_open())
	_chest(100).pressed.emit()
	assert_true(InfoTooltip.is_open())
	assert_false(GrimoireRewards.is_claimed(state, REGION, 100))
