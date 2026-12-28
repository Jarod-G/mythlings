extends GutTest
## #870: the trophies of the Guardians at the camp.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _home: HomeScreen


func _open(levels: Array) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id: String in levels:
		data["campaign"]["stars"][id] = 1
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)
	_home = _main.get_home()


func test_no_trophy_before_a_guardian_is_beaten() -> void:
	await _open(["dunes_10", "dunes_19"])
	assert_eq(_home.get_trophies().get_regions(), [] as Array[String])


func test_only_the_beaten_regions_show_and_tell_their_story() -> void:
	await _open(["dunes_20"])
	assert_eq(_home.get_trophies().get_regions(), ["amber_dunes"] as Array[String])
	_home.open_trophy("amber_dunes")
	assert_true(_home.get_trophy_card().visible)
	assert_eq(_home.get_trophy_card().get_title_text(), tr("trophy.amber_dunes.name"))
	assert_true(_home.close_trophy())
	assert_false(_home.get_trophy_card().visible)


func test_the_house_opens_the_shelf_of_the_four() -> void:
	await _open(["dunes_20", "archipelago_20", "forest_20", "forges_20"])
	assert_true(_home.get_house_spot().visible)
	assert_false(_home.get_shelf().visible)
	_home.get_house_spot().pressed.emit()
	assert_true(_home.get_shelf().visible)
	await wait_process_frames(2)
	var trophies := _home.get_trophies()
	assert_eq(trophies.get_regions().size(), 4)
	for region in trophies.get_regions():
		var rect := trophies.rect_of(region)
		assert_gte(rect.size.x, 44.0)
		assert_true(Rect2(Vector2.ZERO, trophies.size).encloses(rect), region)
		assert_eq(trophies.region_at(rect.get_center()), region)
		assert_true(tr("trophy.%s.story" % region) != "trophy.%s.story" % region)
	_main.go_back()
	assert_false(_home.get_shelf().visible)


func test_no_house_to_tap_without_a_trophy() -> void:
	await _open([])
	assert_false(_home.get_house_spot().visible)


func test_a_new_trophy_drops_only_once() -> void:
	await _open(["dunes_20"])
	var trophies := _home.get_trophies()
	assert_true(_home.has_trophy_alert())
	_home.open_shelf()
	assert_false(_home.has_trophy_alert())
	assert_true(_home.seen.is_seen(HomeScreen.TROPHY_KIND, "amber_dunes"))
	await wait_seconds(1.0)
	_home.close_shelf()
	_home.open_shelf()
	assert_false(trophies.is_dropping("amber_dunes"))


func test_the_card_tells_the_day_and_the_last_blow_when_known() -> void:
	await _open(["dunes_20", "forest_20"])
	_main.player.record_guardian_win("amber_dunes", "ember_fox", NOW)
	_home.open_trophy("amber_dunes")
	var lines := _home.get_trophy_lines()
	var parts := GameDay.of(NOW).split("-")
	assert_true(lines[0].visible and lines[1].visible)
	assert_string_contains(lines[0].text, tr("ui.letter.month.%d" % parts[1].to_int()))
	assert_string_contains(lines[1].text, tr("monster.ember_fox.name"))
	_home.open_trophy("forest_lanterns")
	assert_false(lines[0].visible or lines[1].visible)
