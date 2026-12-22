extends GutTest
## E17-6: the "Défi du Conteur" screen, its card and its placement with the team locked.

const NOW := 1796083200


func _screen(state: PlayerState) -> ChallengeScreen:
	var screen := ChallengeScreen.new()
	screen.clock = func() -> int: return NOW
	add_child_autofree(screen)
	screen.setup(DataLoader.new())
	screen.show_state(state)
	return screen


func test_it_presents_the_puzzle_of_the_day() -> void:
	var screen := _screen(PlayerState.new_game(NOW))
	assert_eq(screen.get_status_text(), "Non tenté")
	assert_eq(screen.get_enemy_buttons().size(), 5)
	assert_eq(screen.get_team_size(), 5)
	var last: Button = screen.get_enemy_buttons()[-1]
	last.pressed.emit()
	assert_eq(screen.get_shown_enemy(), tr("monster.%s.name" % last.get_meta(&"monster_id")))
	watch_signals(screen)
	screen.get_place_button().pressed.emit()
	assert_signal_emitted(screen, "place_requested")


func test_a_won_day_shows_its_turns() -> void:
	var screen := _screen(PlayerState.new_game(NOW))
	assert_eq(screen.status_text({"done": true, "best_turns": 9}), "Réussi en 9 tours")


func test_the_game_places_the_imposed_team_and_pays_a_win() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.player = PlayerState.new_game(NOW)
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	add_child_autofree(main)
	main.show_tab("events")
	assert_true("challenge" in main.get_events().get_shown_ids())
	assert_string_contains(main.get_events().get_card_text("challenge"), "Non tenté")
	main.get_events().get_card("challenge").pressed.emit()
	assert_true(main.get_challenge().visible)
	main.get_challenge().get_place_button().pressed.emit()
	var placement: PlacementScreen = main.get_placement()
	assert_true(placement.visible)
	assert_eq(placement.board.roster.size(), 5, "no other monster can be picked")
	assert_true(placement.board.is_complete())
	var challenge := Challenge.load_from(DataLoader.new())
	var team: Array[Dictionary] = []
	team.assign(challenge.of_day(GameDay.of(NOW))["solution"])
	placement.team_confirmed.emit(team)
	assert_true(challenge.view(main.player, GameDay.of(NOW))["done"])
