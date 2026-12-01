extends GutTest
## E10-32: scrollbars show while a list scrolls, then go.

var _scroll: ScrollContainer


func before_each() -> void:
	var root := Control.new()
	root.size = Vector2(200, 200)
	add_child_autofree(root)
	var director := MotionDirector.new()
	root.add_child(director)
	director.watch(root)
	_scroll = ScrollContainer.new()
	_scroll.size = Vector2(200, 100)
	var content := Control.new()
	content.custom_minimum_size = Vector2(100, 500)
	_scroll.add_child(content)
	root.add_child(_scroll)
	await wait_process_frames(2)


func test_the_bar_is_hidden_until_the_list_moves_then_fades() -> void:
	var bar := _scroll.get_v_scroll_bar()
	assert_eq(bar.modulate.a, 0.0)
	_scroll.theme = load("res://ui/themes/main_theme.tres")
	await wait_process_frames(2)
	assert_eq(bar.size.x, float(UiThemeBuilder.SCROLL_WIDTH))
	_scroll.scroll_vertical = 40
	assert_eq(bar.modulate.a, 1.0)
	await wait_seconds(ScrollFade.REST_SECONDS + ScrollFade.FADE_SECONDS + 0.3)
	assert_eq(bar.modulate.a, 0.0)
	assert_eq(_scroll.scroll_vertical, 40, "scrolling itself unchanged")
