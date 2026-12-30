extends GutTest
## #872: the pale shape, its letter and the thanks on Home.

const HOME := preload("res://scenes/home/home_screen.tscn")


func _home() -> HomeScreen:
	var home: HomeScreen = HOME.instantiate()
	add_child_autofree(home)
	return home


func test_nobody_at_first() -> void:
	assert_false(_home().get_visitor().visible)


func test_a_tap_opens_the_letter_which_leads_to_the_region() -> void:
	var home := _home()
	home.show_visitor({"id": "moss_toad", "region": "forest_lanterns"}, "sylve")
	assert_eq(home.get_visitor().get_mark_text(), "?")
	home.get_visitor().pressed.emit()
	assert_true(home.get_visitor_letter().visible)
	var lines := home.get_visitor_lines()
	assert_eq(lines[0].text, tr("ui.visitor.hint.moss_toad"))
	assert_string_contains(lines[1].text, tr("element.sylve.name"))
	for line in lines:
		assert_false(line.text.contains(tr("monster.moss_toad.name")))
	watch_signals(home)
	home.get_visitor_letter().get_button(0).pressed.emit()
	assert_signal_emitted_with_parameters(home, "visitor_region_requested", ["forest_lanterns"])
	assert_false(home.get_visitor_letter().visible)


## 30/12: on the phone it stood before the trophies.
func test_the_popups_are_drawn_over_the_visitor() -> void:
	var home := _home()
	for popup: Control in [home.get_shelf(), home.get_visitor_letter()]:
		assert_gt(popup.get_index(), home.get_visitor().get_index())


func test_back_closes_the_letter() -> void:
	var home := _home()
	home.show_visitor({"id": "moss_toad", "region": "forest_lanterns"}, "sylve")
	home.get_visitor().pressed.emit()
	assert_true(home.close_visitor())
	assert_false(home.close_visitor())


func test_the_thanks_stay_through_a_refresh() -> void:
	var home := _home()
	home.show_visitor({"thanks": "moss_toad"})
	assert_eq(home.get_visitor().get_mark_text(), tr("ui.visitor.thanks"))
	home.show_visitor({})
	assert_true(home.get_visitor().visible)


## #982: it stands before the giant at every height, on neither the board, the Book nor the door.
func test_its_feet_stay_on_the_clearing_at_every_height() -> void:
	# One home: several at once leave the frame cap of the camp behind them.
	var home := _home()
	home.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for height: int in [640, 770, 800]:
		home.size = Vector2(360, height - 84)
		home.show_visitor({"id": "moss_toad", "region": "forest_lanterns"}, "sylve")
		await wait_process_frames(2)
		var visitor := home.get_visitor()
		assert_eq(visitor.position.y + VisitorSpot.FEET,
				home.get_board_spot().position.y + HomeScreen.VISITOR_DOWN,
				str(height))
		var shape := visitor.get_global_rect()
		for spot: Control in [home.get_book_spot(), home.get_house_spot(),
				home.get_book_button(), home.get_board_spot()]:
			assert_false(shape.intersects(spot.get_global_rect()), "%d %s" % [height, spot])


## #982: a dark shape with a pale outline and eyes that close.
func test_the_shape_has_an_outline_and_eyes() -> void:
	var picture := MonsterSprites.portrait_texture("moss_toad")
	var open := VisitorSpot.shape_of(picture, true).get_image()
	var closed := VisitorSpot.shape_of(picture, false).get_image()
	var eyes := 0
	for y in open.get_height():
		for x in open.get_width():
			if open.get_pixel(x, y) != closed.get_pixel(x, y):
				eyes += 1
	assert_eq(eyes, 8)
	assert_true(open.get_used_rect().encloses(picture.get_image().get_used_rect()))
