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


func test_the_three_tiers_show_at_once() -> void:
	await _open([null, null], 0, 30, 45)
	var panel: TalentPanel = await _talent_choices()
	var tree := panel.get_tree_view()
	for tier in range(1, 4):
		for id in _talents.options("blade", tier):
			assert_true(tree.get_node_button(id).is_visible_in_tree(), id)
	assert_eq(panel.get_selected(), "blade_t1_atk")
	assert_eq(panel.get_title_text(), "Férocité +8 %")
	assert_eq(panel.get_sentence_text(), "Augmente son attaque de 8 %.")
	assert_eq(panel.get_action_text(), "Choisir 30")
	assert_false(panel.get_action_button().disabled)


func test_holding_the_button_chooses_the_talent() -> void:
	await _open()
	var panel: TalentPanel = await _talent_choices()
	panel.get_action_button().long_pressed.emit()
	assert_eq(_state.get_monster(ID)["talents"], ["blade_t1_atk", null, null])
	assert_eq(_state.get_essence("flame"), 470)
	assert_eq(panel.get_tree_view().get_state("blade_t1_atk"), "chosen")
	assert_eq(panel.get_tree_view().get_state("blade_t1_hp"), "dim")
	assert_eq(panel.get_action_text(), "Choisi")
	assert_true(panel.get_action_button().disabled)
	panel.choose("blade_t1_atk")
	assert_eq(_state.get_essence("flame"), 470, "choosing it again costs nothing")
	assert_eq(panel.get_message_text(), "Ce talent est déjà choisi.")
	panel.get_tree_view().get_node_button("blade_t1_hp").pressed.emit()
	assert_eq(panel.get_action_text(), "Changer 30")
	panel.get_action_button().long_pressed.emit()
	assert_eq(_state.get_monster(ID)["talents"][0], "blade_t1_hp")
	assert_eq(_state.get_essence("flame"), 440, "a change pays the tier again")


func test_it_opens_on_the_first_free_tier() -> void:
	await _open([null, null], 0, 30, 500, ["blade_t1_atk", null, null])
	var panel: TalentPanel = await _talent_choices()
	assert_eq(panel.get_tier(), 2)
	panel.select("blade_t2_first_ultimate_discount")
	assert_eq(panel.get_title_text(), "Impatience -15 %")


func test_a_locked_tier_says_its_level() -> void:
	await _open()
	var panel: TalentPanel = await _talent_choices()
	panel.select("blade_t3_cancel_first_hit")
	assert_eq(panel.get_title_text(), "Esquive")
	assert_eq(panel.get_action_text(), "Niveau 40 requis")
	assert_true(panel.get_action_button().disabled)
	assert_eq(panel.get_tree_view().get_state("blade_t3_atk"), "locked")


func test_missing_essences_show_on_the_button() -> void:
	await _open([null, null], 0, 30, 12)
	var panel: TalentPanel = await _talent_choices()
	assert_eq(panel.get_action_text(), "Choisir 12 / 30")
	assert_true(panel.get_action_button().disabled)


## #1011: every role's talents have a picture and a sentence with their value, names fit a column.
func test_every_talent_has_a_picture_a_sentence_and_a_name_that_fits() -> void:
	await _open()
	var panel: TalentPanel = await _talent_choices()
	var rows := DataLoader.new().load_table("talents")
	var font := panel.get_theme_font(&"font", &"SmallLabel")
	for id: String in rows:
		var effect: String = rows[id]["effect"]
		assert_not_null(UiIcons.texture(TalentPanel.ICONS.get(effect, ""), 24), effect)
		var sentence := tr("talent.%s.description" % effect)
		assert_eq(sentence.contains("%s"), not effect in Talents.FLAGS, effect)
		assert_lte(font.get_string_size(tr("talent.%s.name" % effect),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 120.0, effect)


func test_the_screens_below_follow() -> void:
	await _open()
	var stats := _screen.get_stats_text()
	var panel: TalentPanel = await _talent_choices()
	panel.get_action_button().long_pressed.emit()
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


## #1011: the tree, the parchment and the button on the three screen heights, no scroll.
func test_the_talent_tree_fits_every_height() -> void:
	await _open([null, null])
	var panel: TalentPanel = await _talent_choices()
	for height: int in [640, 770, 800]:
		(_main.get_parent() as Control).size = Vector2(360, height)
		await wait_process_frames(3)
		var buttons: Array[Button] = [panel.get_back_button(), panel.get_action_button()]
		for tier in range(1, 4):
			for id in _talents.options("blade", tier):
				buttons.append(panel.get_tree_view().get_node_button(id))
		_assert_targets(buttons, Rect2(_main.global_position, Vector2(360, height)),
				_main.get_nav_bar().get_global_rect())
		assert_lte(panel.get_combined_minimum_size().y, panel.size.y, "%d" % height)
		assert_lte(panel.get_combined_minimum_size().x, 360.0)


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


## E10-62, #1011: the "!" stands on the nodes that can be paid now.
func test_the_bang_stands_on_the_talents_to_pay() -> void:
	await _open()
	var panel: TalentPanel = await _talent_choices()
	var tree := panel.get_tree_view()
	for id in _talents.options("blade", 1):
		assert_true(tree.has_badge(id), id)
	assert_false(tree.has_badge("blade_t3_atk"), "tier not reached")
	panel.get_action_button().long_pressed.emit()
	for id in _talents.options("blade", 1):
		assert_false(tree.has_badge(id), "a filled slot marks nothing")
	assert_true(tree.has_badge("blade_t2_lifesteal"))


func test_no_bang_without_essences_to_pay() -> void:
	await _open([null, null], 0, 30, 0)
	var panel: TalentPanel = await _talent_choices()
	for id in _talents.options("blade", 1):
		assert_false(panel.get_tree_view().has_badge(id), id)
