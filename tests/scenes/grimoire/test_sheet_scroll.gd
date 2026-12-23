extends GutTest
## #577: the whole stats tab is reachable by scrolling, relics and talents included, and a finger
## drag starting on any card or button reaches the scroll.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _grimoire: GrimoireScreen
var _sheet: MonsterSheet
var _frame: Control


func _open(size: Vector2) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"]["ember_fox"] = {"level": 5, "stars": 0,
			"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	_frame = Control.new()
	_frame.size = size
	add_child_autofree(_frame)
	_frame.add_child(_main)
	_main.show_tab("grimoire")
	_grimoire = _main.get_grimoire()
	_grimoire.open_sheet("ember_fox")
	_sheet = _grimoire.get_sheet()
	await wait_process_frames(4)


func test_relics_and_talents_are_reachable() -> void:
	for size: Vector2 in [Vector2(360, 640), Vector2(360, 800)]:
		await _open(size)
		var scroll := _sheet.get_scroll()
		var screen := _grimoire.get_upgrade_screen()
		var view := scroll.get_global_rect()
		for control: Control in [screen.get_relic_slot(0), screen.get_talent_node(1)]:
			scroll.ensure_control_visible(control)
			await wait_process_frames(2)
			assert_true(view.grow(1.0).encloses(control.get_global_rect()),
					"%s at %s" % [control.text, size])
		assert_true(_frame.get_global_rect().encloses(view), "the scroll fits the screen %s" % size)


## Headless has no touch screen, so the drag itself cannot be played: nothing may stop it.
func test_a_drag_on_a_card_or_button_scrolls_the_sheet() -> void:
	await _open(Vector2(360, 640))
	var controls := _sheet.get_scroll().find_children("*", "Control", true, false)
	var stoppers := controls.filter(func(control: Control) -> bool:
		return (control is BaseButton or control is PanelContainer) and control.is_visible_in_tree() \
				and control.mouse_filter == Control.MOUSE_FILTER_STOP)
	assert_eq(stoppers.map(func(control: Control) -> String: return control.get_class()), [])
