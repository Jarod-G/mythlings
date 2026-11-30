extends GutTest
## E10-19: a hold button fills while held, drains on release and flashes when full.

var _button: LongPressButton


func before_each() -> void:
	_button = LongPressButton.new()
	_button.size = Vector2(200, 56)
	add_child_autofree(_button)
	watch_signals(_button)
	# A first long frame (alone, the file starts cold) would swallow the timings.
	await wait_process_frames(2)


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


func test_the_fill_stands_out_on_every_button_style() -> void:
	var theme := UiThemeBuilder.build()
	for style: String in ["Button", "PrimaryButton", "ConfirmButton", "DangerButton", "CardButton",
			"GhostButton", "RoundButton", "NavButton"]:
		for state: String in ["normal", "pressed"]:
			var box: StyleBoxFlat = theme.get_stylebox(state, style)
			var color := UiPalette.BACKGROUND.blend(box.bg_color)
			assert_gte(LongPressButton.contrast(LongPressButton.fill_for(color), color), 3.0,
					"%s %s" % [style, state])


func test_the_fill_is_the_style_under_the_label_while_held() -> void:
	_button.theme = UiThemeBuilder.build()
	_button.theme_type_variation = &"PrimaryButton"
	var before := _button.get_theme_stylebox("normal")
	_button.button_down.emit()
	await wait_seconds(LongPressButton.LONG_PRESS_SECONDS * 0.5)
	var held := _button.get_theme_stylebox("pressed") as HoldFillBox
	assert_not_null(held)
	assert_between(held.share, 0.1, 0.9)
	assert_eq(held.fill.bg_color, UiPalette.PRIMARY_EDGE, "dark on a light button")
	assert_eq(_button.get_theme_color("font_pressed_color"), UiPalette.TEXT)
	_button.button_up.emit()
	_button.pressed.emit()
	await wait_seconds(0.3)
	assert_eq(_button.get_theme_stylebox("normal"), before, "back to its own look")
	assert_false(_button.has_theme_color_override("font_color"))


func test_a_full_hold_gives_the_button_its_look_back() -> void:
	_button.button_down.emit()
	await wait_for_signal(_button.long_pressed, 2.0)
	assert_false(_button.get_theme_stylebox("pressed") is HoldFillBox)
