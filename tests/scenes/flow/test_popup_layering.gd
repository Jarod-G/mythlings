extends GutTest
## #962: what covers the screen covers all of it. A positive `z_index` wins over every later
## sibling, so only what is meant to be on top may have one.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id in ["ember_fox", "tide_sprite"]:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW + 8 * 3600
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func _raised(node: Node) -> Array[String]:
	var found: Array[String] = []
	if node is Toast or node is ProgressionShow:
		return found
	if node is CanvasItem and node.z_index > 0:
		found.append(str(_main.get_path_to(node)))
	for child in node.get_children():
		found.append_array(_raised(child))
	return found


func test_nothing_is_raised_over_the_expedition_panel() -> void:
	assert_true(_main.get_expedition_popup().visible)
	assert_eq(_raised(_main), [] as Array[String])


func test_nothing_is_raised_on_the_monster_sheet() -> void:
	_main.collect_expeditions()
	_main._open_grimoire()
	_main.get_grimoire().open_sheet("ember_fox")
	await wait_process_frames(2)
	assert_eq(_raised(_main), [] as Array[String])


func test_the_dots_stay_over_the_icons() -> void:
	var nav: NavBar = _main.get_nav_bar()
	for tab: String in NavBar.TABS:
		var button: Button = nav.get_tab_button(tab)
		assert_eq(button.get_child(-1).get_class(), "PanelContainer", tab)
