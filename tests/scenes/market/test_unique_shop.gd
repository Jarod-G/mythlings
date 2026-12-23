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
	assert_string_contains(panel.get_picker().get_body_text(), "remboursée")
	(panel.get_picker().get_content().find_child(RELIC, true, false) as Button).pressed.emit()
	assert_eq(_state.get_monster(ID)["relics"][0], {"unique": RELIC})
	assert_gt(_state.get_currency("gold"), gold)
	assert_string_contains(panel.get_relic_text(), tr("relic.%s.name" % RELIC))
	assert_not_null(screen.get_relic_slot(0).icon)
	assert_false(panel.get_forge_button().visible)
	assert_eq(screen.get_relic_slot(0).tooltip_text, tr("relic.%s.name" % RELIC))
	panel.get_remove_button().pressed.emit()
	assert_eq(_state.get_monster(ID)["relics"][0], null)
	assert_true(panel.get_forge_button().visible)
