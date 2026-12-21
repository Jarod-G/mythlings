extends GutTest
## E16-10: the Atelier.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _screen: AtelierScreen
var _conteur: StorytellerScreen
var _state: PlayerState


func before_each() -> void:
	_state = PlayerState.new_game(NOW)
	for currency: String in ["gold", "cloth", "mist_thread"]:
		_state.add_currency(currency, 5000, NOW)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.get_nav_bar().get_tab_button("storyteller").pressed.emit()
	_conteur = _main.get_storyteller_screen()
	_conteur.get_atelier_button().pressed.emit()
	_screen = _conteur.get_atelier()
	await wait_process_frames(2)


func _action(key: String) -> Button:
	return _screen.get_row(key).find_child("Action", true, false)


func _confirm() -> void:
	_screen.get_popup().get_button(0).pressed.emit()
	await wait_process_frames(1)


func test_craft_previews_then_pays_and_reveals_the_item() -> void:
	var gold := _state.get_currency("gold")
	_action("scholar_hat").pressed.emit()
	assert_eq(_state.get_currency("gold"), gold, "nothing before the confirmation")
	var power: Label = _screen.get_popup().find_child("Power", true, false)
	assert_string_contains(power.text, "+")
	await _confirm()
	assert_eq(_state.get_gear_count("scholar_hat", "common", 0), 1)
	assert_lt(_state.get_currency("gold"), gold)
	assert_not_null(_screen.get_popup().find_child("Item", true, false))
	await _confirm()
	assert_eq(_state.get_equipped()["hat"], "scholar_hat:common:0", "worn from the reveal")


func test_missing_material_says_why_and_leads_to_its_source() -> void:
	_state.spend_currency("cloth", _state.get_currency("cloth"), NOW)
	_screen.open_tab("craft")
	var button := _action("scholar_hat")
	assert_true(button.disabled)
	var row := _screen.get_row("scholar_hat")
	assert_not_null(row.find_child("Reason", true, false))
	var source: Button = row.find_child("Source", true, false)
	source.pressed.emit()
	await wait_process_frames(1)
	assert_false(_conteur.visible)


func test_fusion_one_and_all() -> void:
	_screen.open_tab("fuse")
	assert_eq(_screen.get_rows().size(), 1, "only the empty note")
	_state.change_gear("scholar_hat", "common", 0, 3, NOW)
	_state.change_gear("wind_cape", "common", 0, 2, NOW)
	_screen.open_tab("fuse")
	assert_true(_action("wind_cape:common").disabled)
	_action("scholar_hat:common").pressed.emit()
	await _confirm()
	assert_eq(_state.get_gear_count("scholar_hat", "rare", 0), 1)
	_state.change_gear("wind_cape", "common", 0, 1, NOW)
	_screen.open_tab("fuse")
	var all: Button = _screen.get_rows()[0]
	all.pressed.emit()
	assert_eq(_state.get_gear_count("wind_cape", "rare", 0), 1)


func test_forge_shows_milestones_and_raises_the_item() -> void:
	_state.change_gear("scholar_hat", "rare", 0, 1, NOW)
	_screen.open_tab("forge")
	var row := _screen.get_row("scholar_hat:rare:0")
	var texts := row.find_children("*", "Label", true, false).map(
			func(label: Label) -> String: return label.text)
	assert_true(texts.any(func(text: String) -> bool: return "+5, +10" in text))
	_action("scholar_hat:rare:0").pressed.emit()
	await _confirm()
	assert_eq(_state.get_gear_count("scholar_hat", "rare", 1), 1)


func test_recycle_spares_the_worn_item() -> void:
	_state.change_gear("scholar_hat", "common", 0, 1, NOW)
	_state.set_equipped("hat", "scholar_hat:common:0", NOW)
	_screen.open_tab("recycle")
	assert_true(_action("scholar_hat:common:0").disabled)
	_state.change_gear("scholar_hat", "common", 0, 1, NOW)
	_screen.open_tab("recycle")
	_action("scholar_hat:common:0").pressed.emit()
	await _confirm()
	assert_eq(_state.get_gear_count("scholar_hat", "common", 0), 1)


func test_collection_marks_what_was_made() -> void:
	_action("scholar_hat").pressed.emit()
	await _confirm()
	await _confirm()
	_screen.open_tab("collection")
	var row := _screen.get_row("scholar_hat")
	assert_string_starts_with(row.find_child("common", true, false).text, "•")
	assert_string_starts_with(row.find_child("rare", true, false).text, "–")


func test_the_button_warns_of_a_possible_fusion() -> void:
	assert_false(AtelierScreen.has_fusion(_state, StorytellerGear.load_from(DataLoader.new())))
	_state.change_gear("scholar_hat", "common", 0, 3, NOW)
	assert_true(AtelierScreen.has_fusion(_state, StorytellerGear.load_from(DataLoader.new())))


func test_it_fits_the_screen_and_closes() -> void:
	var back: Button = ScreenTemplate.get_header(_screen.get_child(1)).get_child(0)
	assert_true(Rect2(0, 0, 360, 640).encloses(back.get_global_rect()))
	back.pressed.emit()
	assert_false(_screen.visible)


func test_craft_rows_show_item_icon_and_currency_icons() -> void:
	var row := _screen.get_row("scholar_hat")
	assert_not_null(row.find_child("Icon", true, false) as ItemIcon, "icon next to the name")
	var cost := row.find_child("Cost_*", true, false) as CostLabel
	assert_not_null(cost, "cost line is a CostLabel")
