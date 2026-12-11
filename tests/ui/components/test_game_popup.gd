extends GutTest
## E11-4: the one dialog, with a title, content and two buttons at most.


func _popup(place: GamePopup.Place) -> GamePopup:
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	var popup := GamePopup.new(place)
	frame.add_child(popup)
	popup.set_title("Titre")
	var line := GamePopup.make_line()
	line.text = "Une ligne."
	popup.add_content(line)
	popup.add_button("Oui", true)
	popup.add_button("Non")
	return popup


func test_two_buttons_at_most_both_touch_targets() -> void:
	var popup := _popup(GamePopup.Place.CENTER)
	await wait_process_frames(2)
	assert_null(popup.add_button("Trois"))
	assert_push_error("popup")
	for i in GamePopup.MAX_BUTTONS:
		assert_gte(popup.get_button(i).size.y, 48.0)


func test_the_card_sits_where_asked_inside_the_screen() -> void:
	var screen := Rect2(0, 0, 360, 640)
	var tops := {}
	for place: GamePopup.Place in GamePopup.Place.values():
		var popup := _popup(place)
		await wait_process_frames(2)
		var card: Control = popup.get_child(0)
		assert_true(screen.encloses(card.get_rect()), "place %d %s" % [place, card.get_rect()])
		tops[place] = card.position.y
	assert_lt(tops[GamePopup.Place.TOP], tops[GamePopup.Place.CENTER])
	assert_lt(tops[GamePopup.Place.CENTER], tops[GamePopup.Place.BOTTOM])
