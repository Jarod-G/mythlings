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


## Picks the row, then the one button at the bottom.
func _action(key: String) -> Button:
	_screen.pick(key)
	assert_eq(_screen.get_picked(), key)
	return _screen.get_action_button()


func _confirm() -> void:
	_screen.get_popup().get_button(0).pressed.emit()
	await wait_process_frames(1)


func test_craft_previews_then_pays_and_reveals_the_item() -> void:
	var gold := _state.get_currency("gold")
	_action("scholar_hat").pressed.emit()
	assert_eq(_state.get_currency("gold"), gold, "nothing before the confirmation")
	var power: Label = _screen.get_popup().find_child("Power", true, false)
	assert_string_contains(power.text, "+")
	var popup := _screen.get_popup()
	var best: RichTextLabel = popup.find_child("BestFor", true, false)
	assert_eq(best.get_parsed_text(), "Idéal pour : %s" % tr("gear.scholar_hat.best_for"))
	var worn: RichTextLabel = popup.find_child("Worn", true, false)
	assert_eq(worn.get_parsed_text(), "Porté : rien")
	await _confirm()
	assert_eq(_state.get_gear_count("scholar_hat", "common", 0), 1)
	assert_lt(_state.get_currency("gold"), gold)
	assert_not_null(_screen.get_popup().find_child("Item", true, false))
	await _confirm()
	assert_eq(_state.get_equipped()["hat"], "scholar_hat:common:0", "worn from the reveal")


func test_a_craft_row_says_what_the_item_does() -> void:
	var row := _screen.get_row("duelist_hat")
	var sentence: RichTextLabel = row.find_child("Sentence", true, false)
	assert_eq(sentence.get_parsed_text(), "%s +4 %%" % tr("gear.duelist_hat.sentence"))
	assert_eq((row.find_child("Main", true, false) as Label).text, "ATQ +0,3 %")


func test_missing_material_says_why_and_leads_to_its_source() -> void:
	_state.spend_currency("cloth", _state.get_currency("cloth"), NOW)
	_screen.open_tab("craft")
	var button := _action("scholar_hat")
	assert_eq(button.text, tr("ui.atelier.source.cloth"))
	assert_string_contains(_screen.get_reason_text(), tr("gear.cloth.name"))
	var cost := _screen.get_row("scholar_hat").find_child("Cost", true, false) as CostLabel
	assert_string_contains(cost.text, UiPalette.DANGER.to_html(false))
	button.pressed.emit()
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
	var found: Button = row.find_child("common", true, false)
	var missing: Button = row.find_child("rare", true, false)
	assert_true(found.get_meta(&"found"))
	assert_false(missing.get_meta(&"found"))
	assert_eq((row.find_child("Count", true, false) as Label).text, "1 / 5")
	for cell: Button in [found, missing]:
		assert_gte(cell.size.y, 44.0)
		cell.pressed.emit()
		assert_true(InfoTooltip.is_open())
		InfoTooltip.close_open()


## #776: the count, one reward per rarity, the slot filter and back to the Atelier.
func test_collection_counts_rewards_and_filters() -> void:
	_screen.open_tab("collection")
	var found: Control = _screen.get_rows()[0]
	assert_eq((found.find_child("Count", true, false) as Label).text, "0 / 75")
	for rarity: String in PlayerState.GEAR_RARITIES:
		var column: Button = _screen.get_rows()[1].find_child(rarity, true, false)
		assert_gte(column.size.y, 44.0)
		assert_lte(column.get_global_rect().end.x, 360.0)
	assert_eq(_screen.get_rows().size(), 17)
	_screen.get_slot_filter().get_chip("cape").pressed.emit()
	assert_eq(_screen.get_rows().size(), 5)
	var header := ScreenTemplate.get_header(
			_screen.find_children("*", "VBoxContainer", false, false)[0])
	(header.get_child(0) as Button).pressed.emit()
	assert_true(_screen.visible)
	assert_eq(_screen.get_tabs().get_selected(), "craft")


func test_the_button_warns_of_a_possible_fusion() -> void:
	assert_false(AtelierScreen.has_fusion(_state, StorytellerGear.load_from(DataLoader.new())))
	_state.change_gear("scholar_hat", "common", 0, 3, NOW)
	assert_true(AtelierScreen.has_fusion(_state, StorytellerGear.load_from(DataLoader.new())))


func test_it_fits_the_screen_and_closes() -> void:
	var back: Button = ScreenTemplate.get_header(
			_screen.find_children("*", "VBoxContainer", false, false)[0]).get_child(0)
	assert_true(Rect2(0, 0, 360, 640).encloses(back.get_global_rect()))
	back.pressed.emit()
	assert_false(_screen.visible)


func test_craft_rows_show_item_icon_and_currency_icons() -> void:
	var row := _screen.get_row("scholar_hat")
	assert_not_null(row.find_child("Icon", true, false) as ItemIcon, "icon next to the name")
	var cost := row.find_child("Cost", true, false) as CostLabel
	assert_not_null(cost, "cost line is a CostLabel")


## #701: one button names the picked item; the slot filter narrows the rows.
func test_the_bottom_button_names_the_picked_item_and_the_filter_narrows() -> void:
	assert_eq(_action("scholar_hat").text, "Fabriquer le Chapeau de l'Érudit")
	assert_eq(_action("wind_cape").text, "Fabriquer la Cape du Vent")
	_screen.get_slot_filter().get_chip("cape").pressed.emit()
	var rows := _screen.get_rows()
	assert_gt(rows.size(), 0)
	for row in rows:
		assert_string_ends_with(str(row.get_meta(&"key")), "_cape")
	assert_eq(_screen.get_picked(), "wind_cape", "the pick stays when still shown")


func test_the_collection_opens_from_the_header() -> void:
	var header := ScreenTemplate.get_header(_screen.find_children("*", "VBoxContainer", false, false)[0])
	var book: Button = header.get_node("Book")
	assert_gte(book.size.y, 44.0)
	assert_false(_screen.get_tabs().get_chip("collection").visible)
	book.pressed.emit()
	assert_eq(_screen.get_tabs().get_selected(), "collection")
	assert_false(_screen.get_action_button().visible)
	assert_true(book.disabled)


func test_tabs_filter_and_button_stay_on_screen() -> void:
	var area := Rect2(0, 0, 360, 640)
	var bar: float = _main.get_nav_bar().get_global_rect().position.y
	for tab: String in ["craft", "fuse", "forge", "recycle"]:
		var chip := _screen.get_tabs().get_chip(tab)
		assert_true(area.encloses(chip.get_global_rect()), tab)
	var button := _screen.get_action_button()
	assert_true(area.encloses(button.get_global_rect()))
	assert_lte(button.get_global_rect().end.y, bar)
	assert_gte(button.size.y, 44.0)


## #824 review: Android back does what the header arrow does.
func test_android_back_steps_out_of_the_collection_then_the_atelier() -> void:
	_screen.open_tab("collection")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_screen.visible)
	assert_eq(_screen.get_tabs().get_selected(), "craft")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_screen.visible)
	assert_true(_conteur.visible)
