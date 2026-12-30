extends GutTest
## E16-9: the Conteur tab.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _screen: StorytellerScreen
var _state: PlayerState


func before_each() -> void:
	_state = PlayerState.new_game(NOW)
	_state.change_gear("scholar_hat", "common", 0, 1, NOW)
	_state.change_gear("duelist_hat", "rare", 2, 1, NOW)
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
	_screen = _main.get_storyteller_screen()
	await wait_process_frames(2)


func _action(row: Control) -> Button:
	return row.find_child("Action", true, false)


func _effect_text(line: Control) -> String:
	return line.get_parsed_text() if line is RichTextLabel else (line as Label).text


func test_five_empty_slots_and_no_bonus() -> void:
	assert_true(_screen.visible)
	for slot: String in PlayerState.GEAR_SLOTS:
		var button := _screen.get_slot_button(slot)
		assert_true(_screen.get_slot_tile(slot).is_empty(), slot)
		assert_eq(_screen.get_slot_tile(slot).get_badge_text(), "")
		assert_gte(button.size.x, 48.0)
		assert_gte(button.size.y, 48.0)
		assert_true(Rect2(Vector2.ZERO, Vector2(360, 640)).encloses(button.get_global_rect()), slot)
	assert_eq(_screen.get_effect_lines().map(_effect_text), [tr("ui.conteur.no_bonus")])


func test_equip_compare_and_unequip() -> void:
	_screen.get_slot_button("hat").pressed.emit()
	var rows := _screen.get_sheet_rows()
	assert_eq(rows.map(func(row: Control) -> String: return row.get_meta(&"key")),
			["duelist_hat:rare:2", "scholar_hat:common:0"], "best first")
	_action(rows[1]).pressed.emit()
	assert_eq(_state.get_equipped()["hat"], "scholar_hat:common:0")
	assert_string_starts_with(_effect_text(_screen.get_effect_lines()[0]),
			tr("gear.scholar_hat.sentence"))
	_screen.get_slot_button("hat").pressed.emit()
	rows = _screen.get_sheet_rows()
	var compare: Control = rows[0].find_child("Compare", true, false)
	var worn: RichTextLabel = compare.get_node("Worn")
	var new: RichTextLabel = compare.get_node("New")
	assert_string_starts_with(worn.get_parsed_text(), "Porté : ")
	assert_string_starts_with(new.get_parsed_text(), "Nouveau : ")
	assert_string_contains(worn.text, UiPalette.DANGER.to_html(false), "what is lost")
	assert_string_contains(new.text, UiPalette.SECONDARY.to_html(false), "what is gained")
	assert_null(rows[1].find_child("Compare", true, false), "the worn one has nothing to compare")
	assert_eq(_action(rows[1]).text, "Retirer")
	_action(rows[1]).pressed.emit()
	assert_null(_state.get_equipped()["hat"])


func test_appearance_offers_the_unlocked_looks() -> void:
	_screen.get_appearance_button().pressed.emit()
	assert_eq(_screen.get_sheet_rows().map(func(row: Control) -> String: return row.get_meta(&"look")),
			["default"])
	_screen.close_sheet()
	assert_false(_screen.is_sheet_open())


func test_a_worn_item_shows_its_rarity_frame_and_forge_badge() -> void:
	_state.change_gear("duelist_hat", "epic", 7, 1, NOW)
	_state.change_gear("scholar_hat", "common", 0, 1, NOW)
	_screen.get_slot_button("hat").pressed.emit()
	_action(_screen.get_sheet_rows()[0]).pressed.emit()
	var tile := _screen.get_slot_tile("hat")
	assert_eq(tile.rarity, "epic")
	assert_eq(tile.get_badge_text(), "+7")
	assert_eq(tile.get_frame_color(), GearTile.rarity_color("epic"))
	assert_ne(GearTile.rarity_color("epic"), GearTile.rarity_color("rare"))
	assert_true(_screen.get_slot_tile("robe").is_empty(), "the others stay empty")


func test_vos_effets_lists_the_sentence_of_each_worn_item() -> void:
	for key: Array in [["duelist_hat", "hat"], ["spark_boots", "boots"]]:
		_state.change_gear(key[0], "common", 0, 1, NOW)
		_state.set_equipped(key[1], "%s:common:0" % key[0], NOW)
	_screen.show_state(_state)
	var lines := _screen.get_effect_lines().map(_effect_text)
	assert_eq(lines.size(), 3, "two sentences and the statistics")
	assert_eq(lines[0], "%s +4\u00a0%%" % tr("gear.duelist_hat.sentence"))
	assert_eq(lines[1], "%s +6" % tr("gear.spark_boots.sentence"))
	assert_eq(lines[2], "Statistiques : ATQ +0,3\u00a0%, Puissance des compétences +0,5\u00a0%")
	assert_not_null(_screen.find_child("Info", true, false), "the round info button")


func test_the_row_has_the_atelier_button() -> void:
	var button := _screen.get_atelier_button()
	assert_gte(button.size.x, 48.0)
	assert_eq(button.size.y, 48.0)


func test_the_conteur_is_big_and_moves_unless_motion_is_reduced() -> void:
	var sprite := _screen.get_stage().get_sprite()
	assert_gte(sprite.size.x, 48.0 * 3.0, "integer scale of at least x3")
	assert_eq(fmod(sprite.size.x, 48.0), 0.0)
	var base := sprite.get_layer("base")
	Motion.set_reduced(false)
	var first := base.texture
	await wait_seconds(0.3)
	assert_ne(base.texture, first, "idle animation")
	Motion.set_reduced(true)
	await wait_process_frames(3)
	assert_eq(base.texture, first, "still")
	assert_eq(sprite.get_body().scale.y, 1.0)
	assert_eq(_screen.get_stage().get_float_offset(), 0.0)
	Motion.set_reduced(false)


func test_the_aura_appears_with_a_complete_set_and_bursts_at_a_new_tier() -> void:
	var stage := _screen.get_stage()
	assert_eq(stage.get_aura_rarity(), "")
	var models := {"hat": "scholar_hat", "robe": "healer_robe", "cape": "wind_cape",
			"boots": "spark_boots", "grimoire": "chant_book"}
	for slot: String in models:
		_state.change_gear(models[slot], "rare", 0, 1, NOW)
		_state.set_equipped(slot, "%s:rare:0" % models[slot], NOW)
		_screen.show_state(_state)
		assert_eq(stage.get_aura_rarity(), "" if slot != "grimoire" else "rare", slot)
	assert_true(stage.is_bursting(), "a flare at the new tier")
	_state.change_gear("scholar_hat", "common", 0, 1, NOW)
	_state.set_equipped("hat", "scholar_hat:common:0", NOW)
	_screen.show_state(_state)
	assert_eq(stage.get_aura_rarity(), "", "a Common item ends it")


## #714: the island fits, the slots share a row, the feet stand on the island.
func test_the_island_and_the_slot_row() -> void:
	var tops := {}
	for slot: String in PlayerState.GEAR_SLOTS:
		tops[_screen.get_slot_tile(slot).global_position.y] = true
	assert_eq(tops.size(), 1, "one row")
	var stage := _screen.get_stage()
	assert_eq(stage.size, StorytellerIslet.SIZE)
	assert_eq(stage.get_sprite().size.x, 48.0 * StorytellerIslet.ART_SCALE)
	assert_eq(StorytellerIslet.FEET, Vector2(180, 159))
	assert_lte(_screen.get_atelier_button().get_global_rect().end.y, 560.0, "above the navigation bar")
	assert_eq(_screen.get_atelier_button().theme_type_variation, &"PrimaryButton")


## #946: the longest bonus list takes its room from the island, not from the bottom bar.
func test_the_buttons_stay_above_the_bar_with_every_bonus() -> void:
	for worn: Array in [["scholar_hat", "epic"], ["healer_robe", "legendary"], ["wind_cape", "rare"],
			["spark_boots", "epic"], ["chant_book", "mythic"]]:
		_state.change_gear(worn[0], worn[1], 2, 1, NOW)
		var slot := StorytellerGear.load_from(DataLoader.new()).slot_of(worn[0])
		_screen.get_slot_button(slot).pressed.emit()
		for row: Control in _screen.get_sheet_rows():
			if row.get_meta(&"key") == PlayerState.gear_key(worn[0], worn[1], 2):
				_action(row).pressed.emit()
	await wait_process_frames(3)
	var bar_top: float = _main.get_nav_bar().global_position.y
	for button: Button in [_screen.get_appearance_button(), _screen.get_atelier_button()]:
		assert_lte(button.get_global_rect().end.y, bar_top, button.text)


## #714: the sky reaches the slots on every screen, no bare band under the island.
func test_the_sky_reaches_the_slots_on_tall_screens() -> void:
	var frame: Control = _main.get_parent()
	for height: float in [640.0, 780.0, 803.0]:
		frame.size = Vector2(360, height)
		await wait_process_frames(3)
		var slot_top := _screen.get_slot_button("hat").global_position.y - _screen.global_position.y
		assert_gt(_screen.get_sky_bottom(), slot_top, str(height))
