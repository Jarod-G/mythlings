extends GutTest
## E10-19: a hold button fills while held, drains on release and flashes when full.

var _button: LongPressButton


func before_each() -> void:
	_button = LongPressButton.new()
	_button.size = Vector2(200, 56)
	add_child_autofree(_button)
	watch_signals(_button)


func test_the_fill_follows_the_hold_time() -> void:
	assert_eq(_button.get_fill_ratio(), 0.0)
	_button.button_down.emit()
	await wait_seconds(LongPressButton.LONG_PRESS_SECONDS * 0.3)
	var early := _button.get_fill_ratio()
	assert_between(early, 0.1, 0.7)
	await wait_seconds(LongPressButton.LONG_PRESS_SECONDS * 0.3)
	assert_gt(_button.get_fill_ratio(), early)
	assert_signal_not_emitted(_button, "long_pressed")


func test_an_early_release_drains_quickly_and_does_nothing_else() -> void:
	_button.button_down.emit()
	await wait_seconds(0.2)
	_button.button_up.emit()
	_button.pressed.emit()
	await wait_seconds(0.25)
	assert_eq(_button.get_fill_ratio(), 0.0)
	assert_false(_button.is_flashing())
	assert_signal_not_emitted(_button, "long_pressed")
	assert_signal_emit_count(_button, "tapped", 1)


func test_a_full_hold_flashes_then_rests() -> void:
	_button.button_down.emit()
	await wait_for_signal(_button.long_pressed, 2.0)
	assert_true(_button.is_flashing())
	assert_signal_emit_count(_button, "long_pressed", 1)
	_button.button_up.emit()
	_button.pressed.emit()
	assert_signal_not_emitted(_button, "tapped")
	await wait_seconds(LongPressButton.FLASH_SECONDS + 0.1)
	assert_false(_button.is_flashing())
	assert_eq(_button.get_fill_ratio(), 0.0)


func test_a_new_press_starts_from_empty() -> void:
	_button.button_down.emit()
	await wait_seconds(0.2)
	_button.button_up.emit()
	_button.button_down.emit()
	assert_eq(_button.get_fill_ratio(), 0.0)
