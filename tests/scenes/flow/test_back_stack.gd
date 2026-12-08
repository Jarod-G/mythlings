extends GutTest
## E11-5: the header back button and Android back go the same way on every screen: an overlay
## closes first, then the screen goes back towards Home.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 20
	data["campaign"]["stars"] = {"dunes_20": 1}
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func _android_back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


## Where the player stands: Home, a tab, or an overlay over them.
func _where() -> Array:
	var home: HomeScreen = _main.get_home()
	return [_main.is_home_shown(), home.is_settings_open(),
			_main.get_book() != null and _main.get_book().visible,
			_main.get_profile_screen() != null and _main.get_profile_screen().visible]


## Opens with `open`, goes back once with the header button, then once with Android back, from
## the same place; both must land in the same place.
func _both_ways(open: Callable, header_back: Callable, label: String) -> void:
	open.call()
	await wait_process_frames(1)
	header_back.call()
	await wait_process_frames(1)
	var by_button := _where()
	_main.show_home()
	open.call()
	await wait_process_frames(1)
	_android_back()
	await wait_process_frames(1)
	assert_eq(_where(), by_button, label)


func test_every_tab_goes_back_home() -> void:
	for tab: String in NavBar.TABS:
		if tab == "home":
			continue
		_main.show_tab(tab)
		await wait_process_frames(1)
		_android_back()
		await wait_process_frames(1)
		assert_true(_main.is_home_shown(), tab)


func test_settings_book_and_profile_close_the_same_way() -> void:
	var home: HomeScreen = _main.get_home()
	await _both_ways(home.open_settings, func() -> void: home.get_close_button().pressed.emit(),
			"settings")
	await _both_ways(func() -> void: _main.show_book(),
			func() -> void: _main.get_book().get_back_button().pressed.emit(), "book")
	await _both_ways(_main.show_profile,
			func() -> void: _main.get_profile_screen().get_close_button().pressed.emit(), "profile")
	assert_true(_main.is_home_shown())


func test_a_book_chapter_goes_back_to_the_list_then_closes() -> void:
	_main.show_book()
	var book: BookScreen = _main.get_book()
	book.get_chapter_button("fight").pressed.emit()
	book.get_back_button().pressed.emit()
	var by_button := [book.visible, book.get_chapter()]
	book.get_chapter_button("fight").pressed.emit()
	_android_back()
	assert_eq([book.visible, book.get_chapter()], by_button)
	assert_eq(by_button, [true, ""])


func test_a_toast_never_takes_a_touch_and_goes_by_itself() -> void:
	var toast := Toast.show_on(_main, "x", "error")
	assert_eq(toast.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(Toast.show_on(_main, "y").get_text(), "y")
	assert_eq(get_tree().get_nodes_in_group(Toast.GROUP).size(), 1, "the new one replaces it")
	await wait_seconds(Toast.DURATION + 0.3)
	assert_eq(get_tree().get_nodes_in_group(Toast.GROUP).size(), 0)
