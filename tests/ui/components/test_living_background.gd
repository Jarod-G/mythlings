extends GutTest
## The living background of a 5 star sheet (#900).

const NOW := 1800000000
const ID := "tide_sprite"


func after_each() -> void:
	Motion.set_reduced(false)


func _sheet(stars: int, shown: bool) -> MonsterSheet:
	var data := PlayerState.new_game(NOW).to_dict()
	var monster := PlayerState._new_monster(NOW)
	monster["stars"] = stars
	monster["awakened_shown"] = shown
	data["monsters"][ID] = monster
	var sheet := MonsterSheet.new()
	add_child_autofree(sheet)
	sheet.setup(DataLoader.new())
	sheet.show_monster(MonsterCatalog.load_from(DataLoader.new()).get_def(ID),
			PlayerState.from_dict(data))
	return sheet


func test_moves_only_at_five_stars_with_the_awakened_form() -> void:
	assert_true(_sheet(5, true).get_living().is_moving())
	assert_false(_sheet(4, true).get_living().is_moving())
	assert_false(_sheet(5, false).get_living().is_moving())


func test_still_with_reduce_motion_and_when_hidden() -> void:
	var sheet := _sheet(5, true)
	sheet.hide()
	assert_false(sheet.get_living().is_moving())
	sheet.show()
	assert_true(sheet.get_living().is_moving())
	Motion.set_reduced(true)
	assert_false(_sheet(5, true).get_living().is_moving())


func test_a_tall_monster_fits_above_its_feet_under_the_header() -> void:
	var stage := ElementIslet.new()
	add_child_autofree(stage)
	stage.show_monster("sleipnir_steed", "storm", true)
	var portrait := stage.get_portrait()
	var tall := portrait.get_feet_height() - portrait.get_visible_rect().position.y
	stage.fit_height(tall / 2.0)
	assert_almost_eq(portrait.scale.x, 0.5, 0.01)
	assert_almost_eq(portrait.pivot_offset.y, portrait.get_feet_height(), 0.01)
	stage.fit_height(tall * 2.0)
	assert_eq(portrait.scale.x, 1.0)
