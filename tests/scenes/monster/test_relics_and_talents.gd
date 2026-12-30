extends GutTest
## E7-6: relic slots and talent tiers on the monster screen, by long press, through the core.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const ID := "ember_fox"  # a flame blade

var _main: Control
var _grimoire: GrimoireScreen
var _screen: MonsterScreen
var _state: PlayerState
var _upgrades: Upgrades
var _talents: Talents
var _quits := 0


func before_all() -> void:
	var loader := DataLoader.new()
	_upgrades = Upgrades.load_from(loader)
	_talents = Talents.load_from(loader)


func before_each() -> void:
	_quits = 0


func _open(relics: Array = [null, null], gold := 100000, level := 30, essences := 500,
		talents: Array = [null, null, null]) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	data["currencies"]["gold"] = gold
	data["currencies"]["essences"]["flame"] = essences
	data["monsters"][ID] = {"level": level, "stars": 0, "relics": relics,
			"talents": talents, "obtained_at": NOW}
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
	_grimoire.get_cell(ID).pressed.emit()
	_grimoire.get_sheet().get_tab_button("stats").pressed.emit()
	_screen = _grimoire.get_upgrade_screen()
	await wait_process_frames(3)


func _relics() -> RelicPanel:
	_screen.get_relic_slot(0).pressed.emit()
	await wait_process_frames(2)
	return _screen.get_relic_panel()


func _talent_choices() -> TalentPanel:
	# The node of the first free tier, as a player would tap it.
	var chosen: Array = _main.player.get_monster(ID)["talents"]
	_screen.get_talent_node(maxi(chosen.find(null), 0) + 1).pressed.emit()
	await wait_process_frames(2)
	return _screen.get_talent_panel()


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_an_empty_slot_forges_the_chosen_stat() -> void:
	await _open()
	var panel: RelicPanel = await _relics()
	assert_true(panel.visible)
	assert_eq(panel.get_relic_text(), "Que doit-elle renforcer ?")
	assert_eq(panel.get_gold_text(), "100k")
	assert_eq(panel.get_forge_button().text, "Forger : %d" % _upgrades.forge_gold())
	assert_eq(panel.get_forge_button().icon, UiIcons.texture("currency_gold"), "gold on the forge")
	assert_false(panel.get_upgrade_button().visible, "nothing to pay without a relic")
	assert_true(panel.get_pick_button().disabled, "no unique owned")
	panel.get_stat_button("atk").pressed.emit()
	panel.get_forge_button().long_pressed.emit()
	assert_eq(_state.get_monster(ID)["relics"], [{"stat": "atk", "plus": 0}, null])
	assert_eq(_state.get_currency("gold"), 100000 - _upgrades.forge_gold())
	assert_eq(panel.get_relic_text(), "Relique d'attaque +0\n+5 %\n› +6,5 %\nAu niveau +10 : ATQ +20 %")


func test_upgrading_a_relic() -> void:
	await _open([null, {"stat": "hp", "plus": 3}])
	var panel: RelicPanel = await _relics()
	panel.get_slot_button(1).pressed.emit()
	assert_eq(panel.get_relic_text(), "Relique de vie +3\n+9,5 %\n› +11 %\nAu niveau +10 : PV +20 %")
	assert_eq(panel.get_upgrade_button().text, "Améliorer : %d" % _upgrades.upgrade_gold(3))
	assert_eq(panel.get_upgrade_button().icon, UiIcons.texture("currency_gold"), "gold on the upgrade")
	var gold := _state.get_currency("gold")
	panel.get_upgrade_button().long_pressed.emit()
	assert_eq(_state.get_monster(ID)["relics"][1], {"stat": "hp", "plus": 4})
	assert_eq(_state.get_currency("gold"), gold - _upgrades.upgrade_gold(3))


func test_reforging_needs_another_stat() -> void:
	await _open([{"stat": "hp", "plus": 3}, null])
	var panel: RelicPanel = await _relics()
	assert_false(panel.get_forge_button().visible, "worn: upgrade first")
	panel.get_change_button().pressed.emit()
	assert_true(panel.get_stat_button("hp").disabled, "same stat")
	panel.get_stat_button("spd").pressed.emit()
	assert_eq(panel.get_forge_button().text, "Reforger : %d" % _upgrades.forge_gold())
	panel.get_forge_button().long_pressed.emit()
	assert_eq(_state.get_monster(ID)["relics"][0], {"stat": "spd", "plus": 3})


func test_a_full_relic_and_an_empty_purse() -> void:
	await _open([{"stat": "atk", "plus": 10}, null], 0)
	var panel: RelicPanel = await _relics()
	assert_eq(panel.get_upgrade_button().text, "Au maximum")
	assert_true(panel.get_upgrade_button().disabled)
	panel.get_change_button().pressed.emit()
	assert_true(panel.get_forge_button().disabled)
	assert_true(panel.get_forge_button().has_theme_color_override("font_disabled_color"), "red")
	_back()
	assert_true(panel.visible, "back leaves the stat choice first")
	assert_false(panel.get_forge_button().visible)


func test_a_tap_never_spends() -> void:
	await _open([{"stat": "atk", "plus": 1}, null])
	var panel: RelicPanel = await _relics()
	var before := _state.to_dict()
	var button := panel.get_upgrade_button()
	button.button_down.emit()
	button.button_up.emit()
	button.pressed.emit()
	assert_eq(_state.to_dict(), before)
	assert_eq(panel.get_message_text(), "Maintenez un bouton pour valider.")


func test_a_tier_offers_three_talents_with_its_price() -> void:
	await _open([null, null], 0, 30, 45)
	var panel: TalentPanel = await _talent_choices()
	assert_eq(panel.get_tier(), 1)
	assert_eq(panel.get_option_ids(), _talents.options("blade", 1))
	assert_eq(panel.get_cost_text(), "Niveau 10 requis\n45 / 30")
	assert_eq(panel.get_option_button("blade_t1_atk").text,
			"Férocité +8 %\nAugmente l'attaque.")


func test_holding_a_talent_chooses_it() -> void:
	await _open()
	var panel: TalentPanel = await _talent_choices()
	panel.get_option_button("blade_t1_atk").long_pressed.emit()
	assert_eq(_state.get_monster(ID)["talents"], ["blade_t1_atk", null, null])
	assert_eq(_state.get_essence("flame"), 470)
	var chosen := panel.get_option_button("blade_t1_atk")
	assert_string_contains(chosen.text, "choisi")
	assert_false(chosen.disabled)
	chosen.long_pressed.emit()
	assert_eq(_state.get_essence("flame"), 470, "choosing it again costs nothing")
	assert_eq(panel.get_message_text(), "Ce talent est déjà choisi.")
	panel.get_option_button("blade_t1_hp").long_pressed.emit()
	assert_eq(_state.get_monster(ID)["talents"][0], "blade_t1_hp")
	assert_eq(_state.get_essence("flame"), 440, "a change pays the tier again")


func test_it_opens_on_the_first_free_tier() -> void:
	await _open([null, null], 0, 30, 500, ["blade_t1_atk", null, null])
	var panel: TalentPanel = await _talent_choices()
	assert_eq(panel.get_tier(), 2)
	assert_eq(panel.get_option_button("blade_t2_start_energy").text.get_slice("\n", 0), "Élan +15")
	assert_eq(panel.get_option_button("blade_t2_first_ultimate_discount").text.get_slice("\n", 0),
			"Impatience -15 %")


func test_only_the_selected_choice_is_marked() -> void:
	await _open([null, null], 0, 30, 500, ["blade_t1_atk", null, null])
	var panel: TalentPanel = await _talent_choices()
	panel.select_tier(1)
	for tier in range(1, 4):
		assert_eq(panel.get_tier_button(tier).button_pressed, tier == 1, "tier %d" % tier)


func test_a_locked_tier_is_shown_but_disabled() -> void:
	await _open()
	var panel: TalentPanel = await _talent_choices()
	panel.get_tier_button(3).pressed.emit()
	assert_string_starts_with(panel.get_cost_text(), "Niveau 40 requis")
	for id in panel.get_option_ids():
		assert_true(panel.get_option_button(id).disabled, id)
	assert_eq(panel.get_option_button("blade_t3_cancel_first_hit").text.get_slice("\n", 0),
			"Esquive")


func test_the_screens_below_follow() -> void:
	await _open()
	var stats := _screen.get_stats_text()
	var panel: TalentPanel = await _talent_choices()
	panel.get_option_button("blade_t1_atk").long_pressed.emit()
	assert_ne(_screen.get_stats_text(), stats)
	assert_eq(_grimoire.get_sheet().get_stats_text(), _screen.get_stats_text())
	assert_true(panel.visible)


func test_back_closes_one_screen_at_a_time() -> void:
	await _open()
	var panel: RelicPanel = await _relics()
	_back()
	assert_false(panel.visible)
	assert_true(_screen.visible)
	_back()
	assert_false(_screen.visible, "with the sheet")
	assert_false(_grimoire.is_sheet_open())
	assert_eq(_quits, 0)


func test_targets_fit_above_the_navigation_bar() -> void:
	await _open([{"stat": "hp", "plus": 3}, null])
	var talents: TalentPanel = await _talent_choices()
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	var nav: Rect2 = _main.get_nav_bar().get_global_rect()
	var buttons: Array[Button] = [talents.get_back_button()]
	for tier in range(1, 4):
		buttons.append(talents.get_tier_button(tier))
	for id in talents.get_option_ids():
		buttons.append(talents.get_option_button(id))
	_assert_targets(buttons, screen, nav)


## #1010: empty, worn and worn unique, with no scroll on the three screen heights.
func test_the_three_relic_states_fit_every_height() -> void:
	await _open([{"stat": "hp", "plus": 3}, null])
	var panel: RelicPanel = await _relics()
	for height: int in [640, 770, 800]:
		(_main.get_parent() as Control).size = Vector2(360, height)
		for state: String in ["worn", "change", "empty", "unique"]:
			panel.select_slot(1 if state == "empty" else 0)
			if state == "change":
				panel.open_change()
			elif state == "unique":
				_state._data["monsters"][ID]["relics"][0] = {"unique": "frost_mirror"}
				panel.select_slot(0)
			await wait_process_frames(3)
			var buttons: Array[Button] = [panel.get_back_button(), panel.get_slot_button(0),
					panel.get_slot_button(1)]
			for button: Button in [panel.get_forge_button(), panel.get_upgrade_button(),
					panel.get_change_button(), panel.get_remove_button()]:
				if button.is_visible_in_tree():
					buttons.append(button)
			if panel.get_pick_button().is_visible_in_tree():
				buttons.append(panel.get_pick_button())
			if state in ["empty", "change"]:
				for stat in Upgrades.RELIC_STATS:
					buttons.append(panel.get_stat_button(stat))
			_assert_targets(buttons, Rect2(_main.global_position, Vector2(360, height)),
					_main.get_nav_bar().get_global_rect())
			assert_lte(panel.get_combined_minimum_size().y, panel.size.y, "%s %d" % [state, height])
		_state._data["monsters"][ID]["relics"][0] = {"stat": "hp", "plus": 3}


func _assert_targets(buttons: Array[Button], screen: Rect2, nav: Rect2) -> void:
	for i in buttons.size():
		var rect := buttons[i].get_global_rect()
		assert_true(screen.encloses(rect), buttons[i].text)
		assert_lte(rect.end.y, nav.position.y, buttons[i].text)
		assert_gte(rect.size.x, 48.0, buttons[i].text)
		assert_gte(rect.size.y, 48.0, buttons[i].text)
		for j in range(i + 1, buttons.size()):
			assert_false(rect.grow(7.9 / 2.0).intersects(buttons[j].get_global_rect()),
					"%s / %s" % [buttons[i].text, buttons[j].text])


func test_the_relic_panel_fits_the_screen() -> void:
	await _open()
	var panel := await _relics()
	assert_lte(panel.get_combined_minimum_size().x, 360.0)


## E10-62: the free talent slot carries the "!" down to the talent to hold.
func test_the_bang_goes_down_to_the_talent_of_the_free_slot() -> void:
	await _open()
	var panel: TalentPanel = await _talent_choices()
	assert_true(panel.has_tier_badge(1), "the free tier, with a talent to pay")
	assert_false(panel.has_tier_badge(2), "not the next ones")
	for id in panel.get_option_ids():
		assert_true(panel.has_option_badge(id), id)
	panel.get_option_button("blade_t1_atk").long_pressed.emit()
	await wait_process_frames(2)
	assert_false(panel.has_tier_badge(1), "the slot is filled: no mark on its tab")
	assert_true(panel.has_tier_badge(2), "the next free tier")
	panel.select_tier(1)
	for id in panel.get_option_ids():
		assert_false(panel.has_option_badge(id), "a filled slot marks nothing")


func test_no_bang_without_essences_to_pay() -> void:
	await _open([null, null], 0, 30, 0)
	var panel: TalentPanel = await _talent_choices()
	assert_false(panel.has_tier_badge(1))
	for id in panel.get_option_ids():
		assert_false(panel.has_option_badge(id), id)


## E10-68: the forge show tells the relic the core made.
func test_forging_plays_the_forge_show_with_the_core_relic() -> void:
	await _open()
	var panel: RelicPanel = await _relics()
	panel.get_stat_button("atk").pressed.emit()
	panel.get_forge_button().long_pressed.emit()
	var show := panel.progression_show()
	assert_true(show.is_playing())
	await wait_seconds(ProgressionShow.HITS * ProgressionShow.HIT_SECONDS + 0.5)
	assert_eq(show.get_card_text(), "ATQ +5 %")
	show.skip()
