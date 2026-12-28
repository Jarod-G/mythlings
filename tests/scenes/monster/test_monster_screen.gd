extends GutTest
## E7-4: level up and awaken a monster from its screen, by long press, through the core.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _grimoire: GrimoireScreen
var _screen: MonsterScreen
var _state: PlayerState
var _leveling: Leveling
var _upgrades: Upgrades
var _quits := 0


func before_all() -> void:
	var loader := DataLoader.new()
	_leveling = Leveling.load_from(loader)
	_upgrades = Upgrades.load_from(loader)


func before_each() -> void:
	_quits = 0


## Opens the progression screen of ember_fox, at rank 40 so that the weekly cap applies.
func _open(level := 11, stars := 1, xp := 100000, gold := 100000, fragments := 500,
		essences := 500, shards := 0) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	data["currencies"]["gold"] = gold
	data["currencies"]["souls"] = xp
	data["currencies"]["awakening_shards"] = shards
	data["currencies"]["essences"]["flame"] = essences
	data["fragments"] = {"ember_fox": fragments}
	data["monsters"]["ember_fox"] = {"level": level, "stars": stars,
			"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)
	assert_not_null(_state)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: _quits += 1
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	_grimoire = _main.get_grimoire()
	_grimoire.get_cell("ember_fox").pressed.emit()
	_grimoire.get_sheet().get_tab_button("stats").pressed.emit()
	_screen = _grimoire.get_upgrade_screen()
	await wait_process_frames(3)


## What the capped level button says: its title, then the line in place of the price.
func _reason() -> String:
	var parts := PackedStringArray([_screen.get_level_button().text])
	if _screen.get_level_cost_text() != "":
		parts.append(_screen.get_level_cost_text())
	return " : ".join(parts)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_shows_level_stars_and_costs() -> void:
	await _open(11, 1, 340, 1250, 18, 30)
	assert_true(_screen.visible)
	assert_eq(_screen.get_level_text(), "Niveau 11 / 30")
	assert_eq(_screen.get_level_cost_text(), "%d %d"
			% [_leveling.souls_to_next(11), _leveling.gold_to_next(11)], "the price, not the purse")
	var cost := _upgrades.awakening_cost(2)
	assert_eq(_screen.get_stars_text(), "Éveil 1 / 5")
	assert_eq(_screen.get_stars_cost_text(), "18 / %d · 30 / %d"
			% [cost["fragments"], cost["essences"]])


func test_large_numbers_are_rounded() -> void:
	await _open(11, 1, 123456, 2500000)
	assert_eq(_screen.get_level_cost_text(), "%s %s" % [
			NumberFormat.compact(_leveling.souls_to_next(11)),
			NumberFormat.compact(_leveling.gold_to_next(11))])


func test_holding_level_up_calls_the_core() -> void:
	await _open()
	var gold := _state.get_currency("gold")
	var stats := _screen.get_stats_text()
	_screen.get_level_button().long_pressed.emit()
	assert_eq(_state.get_monster("ember_fox")["level"], 12)
	assert_eq(_state.get_currency("gold"), gold - _leveling.gold_to_next(11))
	assert_eq(_screen.get_level_text(), "Niveau 12 / 30")
	assert_ne(_screen.get_stats_text(), stats)
	assert_eq(_screen.get_message_text(), "C'est fait !")


func test_holding_awaken_calls_the_core() -> void:
	await _open()
	var cost := _upgrades.awakening_cost(2)
	_screen.get_awaken_button().long_pressed.emit()
	assert_eq(_state.get_monster("ember_fox")["stars"], 2)
	assert_eq(_state.get_fragments("ember_fox"), 500 - cost["fragments"])
	assert_eq(_state.get_essence("flame"), 500 - cost["essences"])
	assert_eq(_screen.get_stars_text(), "Éveil 2 / 5")


func test_a_tap_changes_nothing_and_asks_to_hold() -> void:
	await _open()
	var before := _state.to_dict()
	for button: LongPressButton in [_screen.get_level_button(), _screen.get_awaken_button()]:
		button.button_down.emit()
		button.button_up.emit()
		button.pressed.emit()
	assert_eq(_state.to_dict(), before)
	assert_eq(_screen.get_message_text(), "Maintenez un bouton pour valider.")


func test_what_the_core_refuses_is_disabled() -> void:
	await _open(11, 1, 0, 0, 0, 0)
	assert_true(_screen.get_level_button().disabled)
	assert_true(_screen.get_awaken_button().disabled)
	assert_eq(_state.get_monster("ember_fox")["level"], 11, "asking changed nothing")


func test_the_maximums_are_announced() -> void:
	await _open(30, 5)
	assert_eq(_reason(), tr("ui.level_cap.titan_button") % [tr("region.amber_dunes.of"), 5])
	assert_eq(_screen.get_stars_cost_text(), "Éveil maximal.")
	assert_true(_screen.get_level_button().disabled)
	assert_true(_screen.get_awaken_button().disabled)


func test_the_sheet_follows_the_upgrade() -> void:
	await _open()
	_screen.get_level_button().long_pressed.emit()
	assert_string_starts_with(_grimoire.get_sheet().get_progress_text(), "Niveau 12")
	assert_true(_screen.visible, "stays on the progression screen")


func test_back_closes_the_sheet() -> void:
	await _open()
	_back()
	assert_false(_screen.visible)
	assert_false(_grimoire.is_sheet_open())
	assert_eq(_quits, 0)


func test_leaving_the_tab_closes_it() -> void:
	await _open()
	_main.show_home()
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	assert_false(_screen.visible)
	assert_false(_grimoire.is_sheet_open())


func test_only_owned_monsters_offer_progression() -> void:
	await _open()
	_grimoire.close_sheet()
	_grimoire.open_sheet("tide_sprite")
	assert_false(_grimoire.get_upgrade_screen().is_visible_in_tree())


func test_holding_level_up_goes_on_level_after_level() -> void:
	await _open()
	var button := _screen.get_level_button()
	button.button_down.emit()
	await wait_seconds(LongPressButton.LONG_PRESS_SECONDS + MonsterScreen.REPEAT_SECONDS * 2.5)
	button.button_up.emit()
	var level: int = _state.get_monster("ember_fox")["level"]
	assert_gte(level, 13)
	await wait_seconds(MonsterScreen.REPEAT_SECONDS * 1.5)
	assert_eq(_state.get_monster("ember_fox")["level"], level, "stops on release")
	assert_eq(_grimoire.get_sheet().get_tab(), "stats")


func test_the_next_level_gain_shows() -> void:
	await _open()
	assert_string_contains(_screen.get_gain_text(), "PV +")
	assert_eq(_screen.get_message_text(), "")


func test_targets_are_big_and_above_the_navigation_bar() -> void:
	await _open()
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	var nav: Rect2 = _main.get_nav_bar().get_global_rect()
	for button: Button in [_screen.get_level_button(), _screen.get_awaken_button(),
			_screen.get_relic_slot(1), _screen.get_talent_node(3)]:
		var rect := button.get_global_rect()
		assert_gte(rect.size.x, 44.0, button.text)
		assert_gte(rect.size.y, 44.0, button.text)
		assert_gte(rect.position.x, screen.position.x, button.text)
		assert_lte(rect.end.x, screen.end.x, button.text)
	var first := _screen.get_level_button().get_global_rect()
	assert_gte(first.position.y, _grimoire.get_sheet().get_scroll().get_global_rect().end.y,
			"pinned under the tabs (#797)")


## E10-67: the awakening card says what the next star gives.
func test_the_awakening_card_names_the_next_gain() -> void:
	await _open()
	assert_string_starts_with(_screen.get_next_star_text(), "Prochaine étoile : PV, ATQ et DÉF +")
	assert_string_ends_with(_screen.get_next_star_text(), " %")


## E10-67: relics and talents show inline, and a tap opens on that slot or tier.
func test_relic_slots_and_talent_tiers_are_inline() -> void:
	await _open()
	assert_eq(_screen.get_relic_slot(0).text, "+")
	assert_string_starts_with(_screen.get_talent_node(3).tooltip_text, "Niv. ")
	_screen.get_talent_node(2).pressed.emit()
	assert_eq(_screen.get_talent_panel().get_tier(), 2)
	_screen.go_back()
	assert_false(_screen.has_open_panel())


## Under the stats (E10-31), the actions scroll with them.
func test_every_upgrade_action_is_reached_by_scrolling() -> void:
	await _open()
	var scroll: ScrollContainer = _grimoire.get_sheet().get_scroll()
	var nav: Rect2 = _main.get_nav_bar().get_global_rect()
	assert_lte(scroll.get_global_rect().end.y, nav.position.y)
	for button: Button in [_screen.get_relic_slot(0), _screen.get_talent_node(1)]:
		scroll.ensure_control_visible(button)
		await wait_process_frames(2)
		assert_true(scroll.get_global_rect().grow(1.0).encloses(button.get_global_rect()),
				button.text)


func test_holding_awaken_with_shards_shows_and_pays_them() -> void:
	var need: int = _upgrades.awakening_cost(2)["fragments"]
	await _open(11, 1, 100000, 100000, need - 8, 500, 10)
	assert_string_contains(_screen.get_stars_cost_text(),
			"%d + 8" % (need - 8))
	_screen.get_awaken_button().long_pressed.emit()
	assert_eq(_state.get_monster("ember_fox")["stars"], 2)
	assert_eq(_state.get_currency("awakening_shards"), 2)



func test_at_the_cap_the_button_says_why_and_leads_to_the_titan() -> void:
	await _open(30)
	var button := _screen.get_level_button()
	assert_eq(_reason(), tr("ui.level_cap.titan_button") % [tr("region.amber_dunes.of"), 5])
	assert_true(button.disabled)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = false
	button.gui_input.emit(tap)
	await wait_process_frames(3)
	# The sheet says so, and leads there (#937).
	var sheet: RankSheet = _main.get_rank_sheet()
	assert_true(sheet.visible)
	sheet.get_go_button().pressed.emit()
	await wait_process_frames(3)
	var map: Control = _main.get_campaign()
	assert_true(map.visible)
	assert_string_contains(map.get_region_title(), tr("region.amber_dunes.name"))


func test_a_rank_that_blocks_is_named() -> void:
	await _open(30)
	var data := _state.to_dict()
	data["storyteller"]["rank"] = 2
	data["monsters"]["ember_fox"]["level"] = 12
	_state = PlayerState.from_dict(data)
	_screen.show_monster(MonsterCatalog.load_from(DataLoader.new()).get_def("ember_fox"), _state)
	assert_eq(_reason(), tr("ui.level_cap.rank_button") % 3)


func test_with_no_titan_left_the_button_waits_for_monday() -> void:
	await _open(30)
	var data := _state.to_dict()
	for id in _leveling.titans:
		data["campaign"]["stars"][id] = 1
	data["monsters"]["ember_fox"]["level"] = 50
	_screen.show_monster(MonsterCatalog.load_from(DataLoader.new()).get_def("ember_fox"),
			PlayerState.from_dict(data))
	assert_eq(_reason(), tr("ui.level_cap.wait") % 50)
