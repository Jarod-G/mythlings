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


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_shows_level_stars_and_costs() -> void:
	await _open(11, 1, 340, 1250, 18, 30)
	assert_true(_screen.visible)
	assert_eq(_screen.get_level_text(), "Niveau 11 / 30")
	assert_eq(_screen.get_level_cost_text(), "Âmes : 340 / %d  ·  Or : 1250 / %d"
			% [_leveling.souls_to_next(11), _leveling.gold_to_next(11)])
	var cost := _upgrades.awakening_cost(2)
	assert_eq(_screen.get_stars_text(), "Éveil 1 / 5")
	assert_eq(_screen.get_stars_cost_text(), "Fragments : 18 / %d  ·  Essences Flamme : 30 / %d"
			% [cost["fragments"], cost["essences"]])


func test_large_numbers_are_rounded() -> void:
	await _open(11, 1, 123456, 2500000)
	assert_string_contains(_screen.get_level_cost_text(), "Âmes : 123.5k / ")
	assert_string_contains(_screen.get_level_cost_text(), "Or : 2.5M / ")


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
	assert_eq(_screen.get_level_cost_text(), "Niveau maximum pour le moment.")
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
			_screen.get_relics_button(), _screen.get_talents_button()]:
		var rect := button.get_global_rect()
		assert_gte(rect.size.x, 48.0, button.text)
		assert_gte(rect.size.y, 48.0, button.text)
		assert_gte(rect.position.x, screen.position.x, button.text)
		assert_lte(rect.end.x, screen.end.x, button.text)
	var first := _screen.get_level_button().get_global_rect()
	assert_lte(first.end.y, nav.position.y, "the level button without scrolling")


## Under the stats (E10-31), the actions scroll with them.
func test_every_upgrade_action_is_reached_by_scrolling() -> void:
	await _open()
	var scroll: ScrollContainer = _grimoire.get_sheet().get_scroll()
	var nav: Rect2 = _main.get_nav_bar().get_global_rect()
	assert_lte(scroll.get_global_rect().end.y, nav.position.y)
	for button: Button in [_screen.get_relics_button(), _screen.get_talents_button(),
			_screen.get_level_button(), _screen.get_awaken_button()]:
		scroll.ensure_control_visible(button)
		await wait_process_frames(2)
		assert_true(scroll.get_global_rect().grow(1.0).encloses(button.get_global_rect()),
				button.text)


func test_holding_awaken_with_shards_shows_and_pays_them() -> void:
	var need: int = _upgrades.awakening_cost(2)["fragments"]
	await _open(11, 1, 100000, 100000, need - 8, 500, 10)
	assert_string_contains(_screen.get_stars_cost_text(),
			"%d fragments + 8 éclats d'éveil" % (need - 8))
	_screen.get_awaken_button().long_pressed.emit()
	assert_eq(_state.get_monster("ember_fox")["stars"], 2)
	assert_eq(_state.get_currency("awakening_shards"), 2)


## E10-53: a bar of the Souls owned over the Souls needed, gold once the level can be bought.
func test_the_level_bar_shows_souls_over_souls_needed() -> void:
	var need := _leveling.souls_to_next(11)
	await _open(11, 1, need / 4, 100000)
	var bar := _screen.get_level_bar()
	assert_almost_eq(bar.value, 25.0, 1.0)
	assert_eq(bar.theme_type_variation, &"EnergyBar")
	assert_true(_screen.get_level_button().disabled)


func test_a_full_bar_with_enough_gold_is_highlighted() -> void:
	await _open(11, 1, 100000, 100000)
	assert_eq(_screen.get_level_bar().value, 100.0)
	assert_eq(_screen.get_level_bar().theme_type_variation, &"ReadyBar")
	assert_false(_screen.get_level_button().disabled)
	await _open(11, 1, 100000, 0)
	assert_eq(_screen.get_level_bar().value, 100.0)
	assert_eq(_screen.get_level_bar().theme_type_variation, &"EnergyBar", "no gold: not ready")


func test_at_the_level_cap_the_bar_is_full() -> void:
	await _open(30, 1, 5, 100000)
	assert_eq(_screen.get_level_bar().value, 100.0)
