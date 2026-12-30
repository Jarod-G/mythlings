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


## Picks the card of `slot`, then the one button.
func _action(key: String, slot := "hat") -> Button:
	_screen.select_slot(slot)
	_screen.pick(key)
	assert_eq(_screen.get_picked(), key)
	return _screen.get_action_button()


func _confirm() -> void:
	_screen.get_popup().get_button(0).pressed.emit()
	await wait_process_frames(1)


func _text(node: String) -> String:
	var found := _screen.get_parchment().find_child(node, true, false)
	if found == null:
		return ""
	return (found as RichTextLabel).get_parsed_text() if found is RichTextLabel \
			else (found as Label).text


func _stats(side: String) -> Array:
	return _screen.get_parchment().find_child(side, true, false).find_children(
			"Stat", "Label", true, false).map(func(label: Label) -> String: return label.text)


func test_craft_acts_at_once_then_wear_the_item() -> void:
	var gold := _state.get_currency("gold")
	_action("scholar_hat").pressed.emit()
	assert_null(_screen.get_popup(), "no confirmation: the parchment said everything")
	assert_eq(_state.get_gear_count("scholar_hat", "common", 0), 1)
	assert_lt(_state.get_currency("gold"), gold)
	_screen.get_show().skip()
	assert_eq(_screen.get_action_text(), tr("ui.conteur.equip"))
	assert_true(_screen.get_continue_button().visible)
	_screen.get_action_button().pressed.emit()
	assert_eq(_state.get_equipped()["hat"], "scholar_hat:common:0")
	assert_false(_screen.get_continue_button().visible)
	assert_eq(_screen.get_action_text(), tr("ui.atelier.tab.craft"))


func test_continue_and_back_leave_the_result() -> void:
	_action("scholar_hat").pressed.emit()
	_screen.go_back()
	assert_false(_screen.get_show().is_playing(), "back skips the show first")
	_screen.go_back()
	assert_true(_screen.visible)
	assert_false(_screen.get_continue_button().visible)


func test_the_parchment_says_what_the_item_does() -> void:
	_action("duelist_hat")
	assert_eq(_text("Title"), "", "the name goes on a short screen")
	(_main.get_parent() as Control).size.y = 800.0
	await wait_process_frames(3)
	assert_eq(_text("Sentence"), "%s +4\u00a0%%" % tr("gear.duelist_hat.sentence"))
	assert_eq(_text("Title"), tr("gear.duelist_hat.name"))
	assert_eq(_text("Note"), "Idéal pour : %s" % tr("gear.duelist_hat.best_for"))
	assert_eq(_stats("Worn"), ["rien"])
	assert_has(_stats("New"), "Perce-armure 4\u00a0%")


func test_losses_and_gains_have_their_arrows() -> void:
	_state.change_gear("duelist_hat", "common", 0, 1, NOW)
	_state.set_equipped("hat", "duelist_hat:common:0", NOW)
	_screen.open_tab("craft")
	_action("scholar_hat")
	var parchment := _screen.get_parchment()
	assert_not_null(parchment.find_child("Worn", true, false).find_child("Down", true, false))
	assert_not_null(parchment.find_child("New", true, false).find_child("Up", true, false))
	assert_has(_stats("Worn"), "Perce-armure 4\u00a0%")


func test_missing_material_is_red_and_leads_to_its_source() -> void:
	_state.spend_currency("cloth", _state.get_currency("cloth"), NOW)
	_screen.open_tab("craft")
	var button := _action("scholar_hat")
	assert_false(button.disabled)
	assert_string_contains(_screen.get_reason_text(), tr("gear.cloth.name"))
	var price := button.find_child("Price", true, false) as CostLabel
	assert_string_contains(price.text, AtelierParchment.LOSS.to_html(false))
	button.pressed.emit()
	await wait_process_frames(1)
	assert_false(_conteur.visible)


func test_fusion_of_commons_is_at_once_and_rarer_ones_ask() -> void:
	_screen.open_tab("fuse")
	assert_eq(_screen.get_rows().size(), 1, "only the empty note")
	_state.change_gear("scholar_hat", "common", 0, 3, NOW)
	_state.change_gear("wind_cape", "common", 0, 2, NOW)
	_screen.open_tab("fuse")
	assert_true(_action("wind_cape:common", "cape").disabled)
	assert_string_contains(_screen.get_reason_text(), "1")
	_action("scholar_hat:common").pressed.emit()
	assert_null(_screen.get_popup())
	assert_eq(_state.get_gear_count("scholar_hat", "rare", 0), 1)
	_state.change_gear("scholar_hat", "rare", 0, 2, NOW)
	_screen.open_tab("fuse")
	_action("scholar_hat:rare").pressed.emit()
	assert_eq(_state.get_gear_count("scholar_hat", "rare", 0), 3, "asked first")
	await _confirm()
	assert_eq(_state.get_gear_count("scholar_hat", "epic", 0), 1)


func test_fuse_all_asks_only_when_a_rare_item_would_go() -> void:
	_state.change_gear("wind_cape", "common", 0, 3, NOW)
	_screen.open_tab("fuse")
	assert_eq(_screen.get_slot(), "cape", "opens on the slot with a fusion")
	_screen.get_fuse_all_button().pressed.emit()
	assert_eq(_state.get_gear_count("wind_cape", "rare", 0), 1)
	_state.change_gear("wind_cape", "rare", 0, 2, NOW)
	_screen.open_tab("fuse")
	_screen.get_fuse_all_button().pressed.emit()
	assert_eq(_state.get_gear_count("wind_cape", "rare", 0), 3, "asked first")
	await _confirm()
	assert_eq(_state.get_gear_count("wind_cape", "epic", 0), 1)


func test_forge_shows_milestones_and_goes_on_with_the_same_item() -> void:
	_state.change_gear("scholar_hat", "rare", 0, 1, NOW)
	_screen.open_tab("forge")
	var button := _action("scholar_hat:rare:0")
	assert_string_contains(_text("Note"), "+5, +10")
	button.pressed.emit()
	assert_null(_screen.get_popup())
	assert_eq(_state.get_gear_count("scholar_hat", "rare", 1), 1)
	_screen.get_show().skip()
	_screen.get_continue_button().pressed.emit()
	assert_eq(_screen.get_picked(), "scholar_hat:rare:1")


func test_recycle_spares_the_worn_item_and_says_what_it_gives() -> void:
	_state.change_gear("scholar_hat", "common", 0, 1, NOW)
	_state.set_equipped("hat", "scholar_hat:common:0", NOW)
	_screen.open_tab("recycle")
	assert_true(_action("scholar_hat:common:0").disabled)
	assert_eq(_screen.get_reason_text(), tr("ui.atelier.worn"))
	assert_eq((_screen.get_row("scholar_hat:common:0").find_child("Effect", true, false)
			as Label).text, tr("ui.atelier.worn_tag"))
	_state.change_gear("scholar_hat", "common", 0, 1, NOW)
	_screen.open_tab("recycle")
	assert_not_null(_screen.get_parchment().find_child("Gives", true, false))
	_action("scholar_hat:common:0").pressed.emit()
	assert_eq(_state.get_gear_count("scholar_hat", "common", 0), 1)


func test_an_empty_slot_has_no_button() -> void:
	_screen.open_tab("forge")
	assert_false(_screen.get_action_button().visible)
	assert_eq(_screen.get_parchment().modulate.a, 0.0, "unseen, its room kept")


func test_collection_marks_what_was_made() -> void:
	_action("scholar_hat").pressed.emit()
	_screen.get_show().skip()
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
	assert_eq(_screen.get_tool(), "craft")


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


## #1000: three cards for Fabriquer, the slot pictures change them.
func test_the_slot_shows_its_three_cards() -> void:
	assert_eq(_screen.get_rows().size(), 3)
	_screen.get_slot_button("cape").pressed.emit()
	for row in _screen.get_rows():
		assert_string_ends_with(str(row.get_meta(&"key")), "_cape")
	assert_eq(_screen.get_picked(), "wind_cape")
	var card := _screen.get_row("wind_cape")
	assert_eq((card.find_child("Name", true, false) as Label).text, tr("gear.wind_cape.short"))
	assert_eq((card.find_child("Effect", true, false) as Label).text, "+4\u00a0% esquive")


func test_the_collection_opens_from_the_header() -> void:
	var header := ScreenTemplate.get_header(_screen.find_children("*", "VBoxContainer", false, false)[0])
	var book: Button = header.get_node("Book")
	assert_gte(book.size.y, 48.0)
	book.pressed.emit()
	assert_eq(_screen.get_tool(), "collection")
	assert_false(_screen.get_action_button().visible)
	assert_true(book.disabled)


## Craft never scrolls, on the three phone shapes; every target is 48 px.
func test_craft_fits_without_scroll_at_every_height() -> void:
	var frame: Control = _main.get_parent()
	for height: float in [640.0, 770.0, 800.0]:
		frame.size.y = height
		await wait_process_frames(10)
		var area := Rect2(0, 0, 360, _main.get_nav_bar().get_global_rect().position.y)
		var scroll: ScrollContainer = _screen.get_rows()[0].get_parent().get_parent()
		assert_lte((scroll.get_child(0) as Control).size.y, scroll.size.y + 0.5, "%s" % height)
		var targets: Array = [_screen.get_action_button()]
		for tool: String in AtelierScreen.TOOLS:
			targets.append(_screen.get_tool_button(tool))
		for slot: String in PlayerState.GEAR_SLOTS:
			targets.append(_screen.get_slot_button(slot))
		targets.append_array(_screen.get_rows())
		for target: Control in targets:
			assert_true(area.encloses(target.get_global_rect()),
					"%s %s %s %s" % [height, target, target.get_global_rect(), area])
			assert_gte(target.size.y, 48.0)
			assert_gte(target.size.x, 48.0)
		assert_true(area.encloses(_screen.get_parchment().get_global_rect()), "%s" % height)


## Longest names and effects included, nothing runs past the screen.
func test_no_card_or_parchment_overflows_at_640() -> void:
	var area := Rect2(0, 0, 360, _main.get_nav_bar().get_global_rect().position.y)
	for slot: String in PlayerState.GEAR_SLOTS:
		_screen.select_slot(slot)
		for row in _screen.get_rows():
			_screen.pick(str(row.get_meta(&"key")))
			await wait_process_frames(2)
			for part: Control in [row, _screen.get_parchment(), _screen.get_action_button()]:
				assert_true(area.encloses(part.get_global_rect()), "%s %s" % [slot, row.get_meta(&"key")])


## #824 review: Android back does what the header arrow does.
func test_android_back_steps_out_of_the_collection_then_the_atelier() -> void:
	_screen.open_tab("collection")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_screen.visible)
	assert_eq(_screen.get_tool(), "craft")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_screen.visible)
	assert_true(_conteur.visible)


## Where the tools, the slots, the cards, the parchment and the button row stand.
func _layout() -> Array:
	var nodes: Array = [_screen.get_tool_button("craft"), _screen.get_slot_button("hat"),
			_screen.get_rows()[0].get_parent().get_parent(), _screen.get_parchment(),
			_screen.get_action_button().get_parent()]
	return nodes.map(func(node: Control) -> Rect2: return node.get_global_rect())


## #1019: one height a screen size, whatever the tool, the materials or a craft.
func test_nothing_moves_between_tools_and_after_a_craft() -> void:
	var frame: Control = _main.get_parent()
	for height: float in [640.0, 770.0, 800.0]:
		frame.size.y = height
		_screen.open_tab("craft")
		await wait_process_frames(10)
		var still := _layout()
		_action("scholar_hat").pressed.emit()
		_screen.get_show().skip()
		await wait_process_frames(3)
		assert_eq(_layout(), still, "%s after a craft" % height)
		for poor: bool in [false, true]:
			if poor:
				for currency: String in ["gold", "cloth", "mist_thread"]:
					_state._data["currencies"][currency] = 0
			for tool: String in AtelierScreen.TOOLS:
				_screen.open_tab(tool)
				for slot: String in PlayerState.GEAR_SLOTS:
					_screen.select_slot(slot)
					await wait_process_frames(3)
					assert_eq(_layout(), still, "%s %s %s poor %s" % [height, tool, slot, poor])
		for currency: String in ["gold", "cloth", "mist_thread"]:
			_state.add_currency(currency, 5000, NOW)
		assert_lte(still[4].end.y, _main.get_nav_bar().get_global_rect().position.y, "%s" % height)


## #1019: the picture of a card never covers its words.
func test_no_card_picture_runs_over_the_name() -> void:
	for slot: String in PlayerState.GEAR_SLOTS:
		_screen.select_slot(slot)
		await wait_process_frames(3)
		for row in _screen.get_rows():
			var picture := row.find_child("Picture", true, false) as PixelArt
			assert_lte(picture.texture.get_height() * picture.zoom, picture.size.y, str(row.get_meta(&"key")))


## #1019: a name is in the colour of its picture, on every rarity.
func test_an_item_name_has_the_colour_of_its_rarity() -> void:
	_action("scholar_hat").pressed.emit()
	for rarity: String in PlayerState.GEAR_RARITIES:
		assert_eq(GearLines.name_color(rarity), ConteurSprite.PALETTES[rarity][2], rarity)
	_state._data["gear"].append({"model": "scholar_hat", "rarity": "rare", "plus": 0, "count": 1})
	_screen.open_tab("forge")
	var label := _screen.get_row("scholar_hat:rare:0").find_child("Name", true, false) as Label
	assert_eq(label.get_theme_color(&"font_color"), GearLines.name_color("rare"))
