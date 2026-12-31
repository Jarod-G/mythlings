extends GutTest
## LayoutCheck: what it reports and what it leaves alone.

const SIZE := Vector2(360, 640)

var _page: Control


func before_each() -> void:
	_page = Control.new()
	_page.size = SIZE
	add_child_autofree(_page)


func _label(text: String, at: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	_page.add_child(label)
	return label


func _panel(rect: Rect2) -> ColorRect:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	_page.add_child(panel)
	return panel


func _found() -> PackedStringArray:
	await wait_process_frames(2)
	return LayoutCheck.run(_page, SIZE)


func test_texts_apart_are_fine() -> void:
	_label("Forge", Vector2(20, 20))
	_label("Fusion", Vector2(20, 90))
	assert_eq(await _found(), PackedStringArray())


func test_a_text_on_another_is_reported() -> void:
	_label("Forge", Vector2(20, 20))
	_label("Fusion", Vector2(24, 26))
	assert_eq((await _found()).size(), 1)


func test_a_text_cut_by_a_panel_is_reported() -> void:
	_label("Un titre assez long", Vector2(20, 20))
	_panel(Rect2(60, 0, 200, 200))
	assert_string_contains("".join(await _found()), "is cut by")


func test_a_text_wholly_under_a_page_is_not() -> void:
	_label("Forge", Vector2(20, 20))
	_panel(Rect2(Vector2.ZERO, SIZE))
	assert_eq(await _found(), PackedStringArray())


func test_a_text_leaving_the_screen_is_reported() -> void:
	_label("Un titre assez long", Vector2(300, 20))
	assert_string_contains("".join(await _found()), "leaves the screen")
