extends GutTest
## E2-4, E10-17: the result screen shows the outcome of the C1 `end` event on its ribbon, one main
## button at the bottom and the secondary icon buttons under it.

const SCENE := "res://scenes/result/result_screen.tscn"

var _screen: ResultScreen


func before_each() -> void:
	_screen = load(SCENE).instantiate()
	add_child_autofree(_screen)


func test_outcome_comes_from_the_end_event() -> void:
	for case: Array in [["player", "Victoire !"], ["enemy", "Défaite"], ["none", "Temps écoulé"]]:
		_screen.show_result({"type": "end", "winner": case[0]})
		assert_eq(_screen.get_outcome_text(), case[1], case[0])


func _shown_buttons() -> Array:
	return _screen.find_children("*", "BaseButton", true, false).filter(
			func(button: Button) -> bool: return button.visible)


func test_continue_is_the_only_main_button_without_a_next_step() -> void:
	assert_eq(_shown_buttons().size(), 4)
	var main := _screen.get_continue_button()
	assert_eq(main.text, "Continuer")
	assert_eq(main.theme_type_variation, &"PrimaryButton")
	assert_false(_screen.get_leave_button().visible, "Continue does what it would")
	assert_true(_screen.get_home_button().visible)
	assert_eq(_screen.get_home_button().text, "Accueil")
	assert_eq(_screen.get_home_button().icon, UiIcons.texture("nav_home", 16))
	assert_false(_screen.get_next_button().visible)
	assert_eq(_screen.get_replay_button().text, "Revoir")
	assert_eq(_screen.get_edit_team_button().text, "Équipe")
	for button: Button in [_screen.get_replay_button(), _screen.get_edit_team_button()]:
		assert_not_null(button.icon, button.text)
		assert_eq(button.theme_type_variation, &"GhostButton", button.text)


func test_a_next_step_is_the_main_button_with_four_secondary_ones() -> void:
	_screen.offer_campaign("Niveau suivant : 3")
	assert_eq(_shown_buttons().size(), 5)
	assert_false(_screen.get_continue_button().visible)
	assert_true(_screen.get_next_button().visible)
	assert_eq(_screen.get_next_button().theme_type_variation, &"PrimaryButton")
	assert_eq(_screen.get_leave_button().text, "Carte")
	assert_not_null(_screen.get_leave_button().icon)
	assert_true(_screen.get_home_button().visible)


func test_continue_leaves_the_result() -> void:
	watch_signals(_screen)
	_screen.get_continue_button().pressed.emit()
	assert_signal_emit_count(_screen, "leave_requested", 1)
	assert_signal_not_emitted(_screen, "home_requested")


func test_the_ribbon_shines_for_a_victory_only() -> void:
	_screen.show_result({"type": "end", "winner": "player"})
	assert_true(_screen.get_banner().is_victory())
	_screen.show_result({"type": "end", "winner": "enemy"})
	assert_false(_screen.get_banner().is_victory())


func test_pressing_edit_team_asks_for_placement_only() -> void:
	watch_signals(_screen)
	_screen.get_edit_team_button().pressed.emit()
	assert_signal_emit_count(_screen, "edit_team_requested", 1)
	assert_signal_not_emitted(_screen, "replay_requested")
	assert_signal_not_emitted(_screen, "home_requested")


func test_pressing_home_asks_for_home() -> void:
	watch_signals(_screen)
	_screen.get_home_button().pressed.emit()
	assert_signal_emit_count(_screen, "home_requested", 1)
	assert_signal_not_emitted(_screen, "replay_requested")


func test_home_shows_in_every_mode_win_or_defeat() -> void:
	for winner: String in ["player", "enemy"]:
		for mode: String in ["campaign", "well", "boss"]:
			var screen: ResultScreen = load(SCENE).instantiate()
			add_child_autofree(screen)
			if mode == "campaign":
				screen.offer_campaign("Niveau suivant : 3" if winner == "player" else "")
			elif mode == "well":
				screen.offer_well("Étage suivant : 3" if winner == "player" else "")
			screen.show_result({"type": "end", "winner": winner})
			assert_true(screen.get_home_button().visible, "%s %s" % [mode, winner])
			watch_signals(screen)
			screen.get_home_button().pressed.emit()
			assert_signal_emitted(screen, "home_requested", "%s %s" % [mode, winner])
			assert_signal_not_emitted(screen, "leave_requested")


func test_main_button_is_over_the_secondary_ones_and_targets_are_big() -> void:
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	_screen.reparent(frame, false)
	_screen.offer_campaign("Niveau suivant : 3")
	await wait_process_frames(2)
	var main := _screen.get_next_button().get_global_rect()
	assert_almost_eq(main.get_center().x, 180.0, 1.0)
	assert_gt(main.get_center().y, 480.0)
	var rects: Array[Rect2] = []
	for button: Button in [_screen.get_replay_button(), _screen.get_edit_team_button(),
			_screen.get_leave_button(), _screen.get_home_button()]:
		rects.append(button.get_global_rect())
		assert_gte(rects[-1].position.y - main.end.y, 8.0, button.text)
		assert_true(frame.get_global_rect().encloses(rects[-1]), button.text)
		assert_lt(rects[-1].size.y, main.size.y, "%s is smaller than the main button" % button.text)
		assert_lte(rects[-1].size.y, 56.0, button.text)
	rects.append(main)
	for i in rects.size():
		assert_gte(rects[i].size.y, 48.0, "button %d" % i)
		for j in range(i + 1, rects.size()):
			assert_false(rects[i].grow(7.9).intersects(rects[j]), "buttons %d and %d" % [i, j])


func test_pressing_replay_asks_for_a_replay() -> void:
	watch_signals(_screen)
	_screen.get_replay_button().pressed.emit()
	assert_signal_emit_count(_screen, "replay_requested", 1)


func _defeat() -> void:
	_screen.set_defeat({"line": "Niveau 3 · Dunes d'ambre · 23 s", "team": 800,
			"recommended": 1200, "tips": [{"kind": DefeatTips.CRAFT, "model": "scholar_hat",
					"text": "Fabriquez : Chapeau de l'Érudit", "icon": "currency_cloth"}]})
	_screen.show_result({"type": "end", "winner": "enemy"})


func test_a_defeat_compares_the_powers_and_gives_tips() -> void:
	_defeat()
	var texts := _screen.get_defeat_texts()
	for text: String in ["Niveau 3 · Dunes d'ambre · 23 s", "Puissance 800",
			"Conseillée 1200", "Fabriquez : Chapeau de l'Érudit"]:
		assert_has(Array(texts), text)
	watch_signals(_screen)
	_screen.get_tip_buttons()[0].pressed.emit()
	assert_signal_emitted(_screen, "tip_requested")


func test_a_defeat_puts_retrying_first() -> void:
	_defeat()
	var retry := _screen.get_retry_button()
	assert_eq(retry.text, "Réessayer")
	assert_eq(retry.theme_type_variation, &"PrimaryButton")
	assert_false(_screen.get_continue_button().visible)
	assert_eq(_screen.get_leave_button().text, "Carte")
	assert_true(_screen.get_leave_button().visible)
	assert_eq(_screen.get_edit_team_button().theme_type_variation, &"GhostButton")
	assert_true(_screen.get_home_button().visible)
	watch_signals(_screen)
	_screen.get_retry_button().pressed.emit()
	assert_signal_emitted(_screen, "retry_requested")


## #746: the "Bilan" of the fight.
func test_the_summary_sorts_the_team_and_crowns_the_best() -> void:
	var screen: ResultScreen = load("res://scenes/result/result_screen.tscn").instantiate()
	add_child_autofree(screen)
	assert_false(screen.get_summary_button().visible)
	var unit := {"uid": "p0", "monster_id": "ember_fox", "damage": 10, "healing": 0,
			"shielding": 0, "taken": 5, "alive": 3.0}
	var second := unit.merged({"uid": "p1", "monster_id": "granite_ram", "damage": 30,
			"healing": 4, "shielding": 6}, true)
	screen.set_summary({"units": [unit, second], "other": 60}, true, {})
	screen.show_result({"winner": "enemy"})
	screen.get_summary_button().pressed.emit()
	await wait_process_frames(2)
	var panel := screen.get_summary_panel()
	assert_true(panel.visible)
	var rows := panel.get_rows()
	assert_eq(rows.map(func(row: Node) -> String: return row.get_meta(&"monster_id")),
			["granite_ram", "ember_fox", ""])
	assert_eq(rows.map(func(row: Node) -> bool: return row.get_meta(&"best")), [true, false, false])
	var shown: Array = rows[0].find_children("*", "Label", true, false).map(
			func(label: Label) -> String: return label.text)
	assert_has(shown, "30 · 30 %")
	panel.get_tab_button("healing").pressed.emit()
	assert_eq(panel.get_rows()[0].get_meta(&"value"), 10)
	assert_eq(panel.get_rows().size(), 2, "no Autres line outside damage")
	panel.get_close_button().pressed.emit()
	assert_false(panel.visible)


## Review of #752: opening again left the last tab lit beside "Dégâts".
func test_only_one_tab_of_the_summary_is_pressed() -> void:
	var panel := SummaryPanel.new()
	add_child_autofree(panel)
	var pressed := func() -> Array:
		return SummaryPanel.TABS.filter(
				func(tab: String) -> bool: return panel.get_tab_button(tab).button_pressed)
	panel.open({"units": [], "other": 0}, false)
	panel.select("healing")
	assert_eq(pressed.call(), ["healing"])
	panel.close()
	panel.open({"units": [], "other": 0}, false)
	assert_eq(pressed.call(), ["damage"])


## #796: the team stands on its hill, dimmed around the fire after a defeat.
func test_the_team_stands_on_its_hill() -> void:
	var unit := {"uid": "p0", "monster_id": "ember_fox", "damage": 10, "healing": 0,
			"shielding": 0, "taken": 5, "alive": 3.0}
	var second := unit.merged({"uid": "p1", "monster_id": "granite_ram", "damage": 30}, true)
	for winner: String in ["player", "enemy"]:
		var screen: ResultScreen = load(SCENE).instantiate()
		add_child_autofree(screen)
		screen.set_summary({"units": [unit, second], "other": 0}, false, {})
		screen.show_result({"type": "end", "winner": winner})
		var scene := screen.get_scene()
		assert_eq(scene.get_portraits().size(), 2, winner)
		assert_string_ends_with(scene.get_art(), "win.png" if winner == "player" else "lose.png")
		assert_eq(scene.get_portraits()[0].modulate == Color.WHITE, winner == "player")
		if winner == "player":
			assert_string_contains(screen.get_best_text(), tr("monster.granite_ram.name"))
			assert_string_contains(screen.get_best_text(), "30")
		else:
			assert_string_contains(screen.get_best_text(), "30")


## #796: after a defeat, the tips take the place of the best fighter.
func test_tips_move_the_summary_to_the_bottom_row() -> void:
	_screen.set_summary({"units": [{"uid": "p0", "monster_id": "ember_fox", "damage": 10,
			"healing": 0, "shielding": 0, "taken": 5, "alive": 3.0}], "other": 0}, false, {})
	_defeat()
	assert_eq(_screen.get_best_text(), "")
	assert_eq(_screen.get_summary_button().get_parent(),
			_screen.get_replay_button().get_parent())


func test_the_whole_team_fits_between_the_edges() -> void:
	var ids: Array = ["ember_fox", "pond_kappa", "granite_ram", "stone_komainu", "sun_cobra"]
	for width: float in [360.0, 412.0]:
		for count in range(1, 6):
			for victory: bool in [true, false]:
				var parent := Control.new()
				parent.size = Vector2(width, 640)
				add_child_autofree(parent)
				var scene := TeamScene.new()
				parent.add_child(scene)
				scene.show_team(ids.slice(0, count), {}, victory)
				var what := "%d at %d, victory %s" % [count, width, victory]
				assert_eq(scene.size.x, width, what)
				for portrait: MonsterPortrait in scene.get_portraits():
					var rect := portrait.get_visible_rect()
					rect.position += portrait.position
					assert_gte(rect.position.x, 0.0, what)
					assert_lte(rect.end.x, scene.size.x, what)
