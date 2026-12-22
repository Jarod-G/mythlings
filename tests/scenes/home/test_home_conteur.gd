extends GutTest
## E16-15: the Storyteller casts behind the Home team.

const TEAM: Array[String] = ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _backdrop: HomeBackdrop
var _boosted: Array[int] = []


func before_each() -> void:
	_boosted = []
	_backdrop = HomeBackdrop.new()
	_backdrop.size = Vector2(360, 640)
	add_child_autofree(_backdrop)
	_backdrop.set_team(PackedStringArray(TEAM))
	_backdrop.get_conteur().monster_boosted.connect(func(i: int) -> void: _boosted.append(i))


func _run(seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		_backdrop.step(0.05)


func test_they_stand_behind_the_team() -> void:
	var conteur := _backdrop.get_conteur()
	assert_true(conteur.visible)
	for body in _backdrop.get_bodies():
		assert_lt(conteur.get_index(), body.get_index())
		assert_gt(conteur.fx.get_index(), body.get_index())


func test_the_cast_reaches_every_monster_in_order_and_comes_back() -> void:
	_run(4.0)
	assert_eq(_boosted, [0, 1, 2, 3, 4] as Array[int])
	_run(10.0)
	assert_eq(_boosted.size(), 5, "not before 15 seconds")
	_run(12.0)
	assert_eq(_boosted.size(), 10)


func test_reduced_motion_casts_nothing() -> void:
	_backdrop.set_reduce_motion(true)
	_run(30.0)
	assert_eq(_boosted, [] as Array[int])
	assert_false(_backdrop.get_conteur().is_casting())


func test_the_colour_follows_the_best_rarity_worn() -> void:
	var conteur := _backdrop.get_conteur()
	conteur.dress({"hat": null, "robe": null}, "default")
	assert_eq(conteur.get_rarity(), "")
	conteur.dress({"hat": "scholar_hat:mythic:0", "robe": "healer_robe:rare:2"}, "default")
	assert_eq(conteur.get_rarity(), "mythic")


func test_no_team_no_storyteller() -> void:
	_backdrop.set_team(PackedStringArray())
	assert_false(_backdrop.get_conteur().visible)
