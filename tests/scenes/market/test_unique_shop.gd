extends GutTest
## E13-8: the unique relics, bought in the Marché and worn from the sheet.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const ID := "ember_fox"
const RELIC := "ember_fang"

var _main: Control
var _state: PlayerState


func _open(shards: int, uniques: Array = [], relics: Array = [null, null]) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	data["currencies"]["mist_shards"] = shards
	data["uniques"] = uniques
	data["monsters"][ID] = {"level": 30, "stars": 0, "relics": relics,
			"talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


func test_the_shop_sells_each_relic_once_for_mist_shards() -> void:
	await _open(70)
	_main.get_nav_bar().get_tab_button("shop").pressed.emit()
	_main.get_market().get_card("unique_relics").pressed.emit()
	var shop: UniqueShopScreen = _main.get_unique_shop()
	assert_true(shop.visible)
	assert_string_contains(shop.get_card_text(RELIC), tr("relic.%s.desc" % RELIC))
	assert_not_null(shop.get_icon(RELIC))
	shop.get_card(RELIC).pressed.emit()
	assert_eq(shop.get_popup().get_title_text(), tr("relic.%s.name" % RELIC))
	shop.get_popup().get_buy_button().pressed.emit()
	assert_eq(_state.get_uniques(), [RELIC])
	assert_eq(_state.get_currency("mist_shards"), 10)
	assert_true(shop.get_card(RELIC).disabled)
	assert_string_contains(shop.get_card_text(RELIC), "À vous")
	assert_true(shop.get_card("tide_chalice").disabled, "not enough shards")
	shop.get_popup().close()
	_main.go_back()
	assert_true(_main.get_market().visible)
	assert_false(shop.visible)


func test_the_sheet_equips_it_over_a_forged_relic_and_removes_it() -> void:
	await _open(0, [RELIC], [{"stat": "atk", "plus": 0}, null])
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	var grimoire: GrimoireScreen = _main.get_grimoire()
	grimoire.get_cell(ID).pressed.emit()
	grimoire.get_sheet().get_tab_button("stats").pressed.emit()
	var screen: MonsterScreen = grimoire.get_upgrade_screen()
	await wait_process_frames(2)
	screen.get_relic_slot(0).pressed.emit()
	var panel: RelicPanel = screen.get_relic_panel()
	var gold := _state.get_currency("gold")
	panel.get_pick_button().pressed.emit()
	var display := panel.get_display()
	assert_true(display.visible)
	assert_eq(display.get_picked(), RELIC)
	assert_string_contains(display.get_text(), "remboursée")
	assert_eq(display.get_action_button().text, "Équiper")
	display.get_action_button().pressed.emit()
	assert_false(display.visible)
	assert_eq(_state.get_monster(ID)["relics"][0], {"unique": RELIC})
	assert_gt(_state.get_currency("gold"), gold)
	assert_string_contains(panel.get_relic_text(), tr("relic.%s.name" % RELIC))
	assert_not_null(screen.get_relic_slot(0).icon)
	assert_false(panel.get_forge_button().visible)
	assert_eq(screen.get_relic_slot(0).tooltip_text, tr("relic.%s.name" % RELIC))
	panel.get_remove_button().pressed.emit()
	assert_eq(_state.get_monster(ID)["relics"][0], null)
	assert_true(panel.get_forge_button().visible)


## #1031: free, worn by another, own, not owned, and the other slot already unique.
func test_the_display_names_the_wearer_and_takes_from_them() -> void:
	await _open(0, [RELIC, "tide_chalice"])
	var other := "granite_ram"
	var data := _state.to_dict()
	data["monsters"][other] = {"level": 1, "stars": 0, "relics": [{"unique": RELIC}, null],
			"talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)
	_main.player = _state
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	var grimoire: GrimoireScreen = _main.get_grimoire()
	grimoire.get_cell(ID).pressed.emit()
	grimoire.get_sheet().get_tab_button("stats").pressed.emit()
	var screen: MonsterScreen = grimoire.get_upgrade_screen()
	await wait_process_frames(2)
	screen.get_relic_slot(0).pressed.emit()
	var panel: RelicPanel = screen.get_relic_panel()
	panel.get_pick_button().pressed.emit()
	var display := panel.get_display()
	assert_eq(display.get_picked(), "tide_chalice", "opens on the free one")
	assert_string_contains(display.get_text(), "Libre, dans votre sac.")
	assert_true(display.get_cell_wearer(RELIC).visible)
	display.get_cell(RELIC).pressed.emit()
	assert_string_contains(display.get_text(), tr("monster.%s.name" % other))
	assert_string_contains(display.get_action_button().text, "Prendre à")
	for height: int in [640, 770, 800]:
		(_main.get_parent() as Control).size = Vector2(360, height)
		await wait_process_frames(3)
		assert_lte(display.get_action_button().get_global_rect().end.y,
				_main.get_nav_bar().get_global_rect().position.y, "%d" % height)
		assert_lte(panel.get_combined_minimum_size().x, 360.0)
	display.get_action_button().pressed.emit()
	assert_eq(_state.get_monster(other)["relics"][0], null)
	assert_eq(_state.get_monster(ID)["relics"][0], {"unique": RELIC})
	panel.get_slot_button(1).pressed.emit()
	panel.get_pick_button().pressed.emit()
	display.get_cell("tide_chalice").pressed.emit()
	assert_true(display.get_action_button().disabled, "one unique a monster")
	assert_string_contains(display.get_text(), tr("ui.monster.unique_one"))
	panel.get_slot_button(0).pressed.emit()
	panel.get_pick_button().pressed.emit()
	display.get_cell(RELIC).pressed.emit()
	assert_eq(display.get_action_button().text, "Retirer")
	display.get_cell("frost_mirror").pressed.emit()
	assert_false(display.visible and _main.get_unique_shop() == null)
	assert_true(_main.get_unique_shop().visible, "not owned: to the shop")
