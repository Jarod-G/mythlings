extends "res://tests/journeys/driver.gd"
## The six journeys of #906.

const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]


## A player with five monsters, plenty of every currency and Rank 30.
func _veteran(level := 5) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	for currency: String in data["currencies"]:
		if currency != "essences":
			# Not more: three-digit thousands push the camp's chips off the screen (bug filed).
			data["currencies"][currency] = 50000
	for element: String in data["currencies"]["essences"]:
		data["currencies"]["essences"][element] = 999
	data["fragments"]["ember_fox"] = 999
	data["storyteller"]["rank"] = 30
	var made := PlayerState.from_dict(data)
	assert_not_null(made)
	return made


func _new_player() -> PlayerState:
	var made := PlayerState.new_game(NOW)
	StarterTeam.load_from(DataLoader.new()).grant(made, NOW)
	return made


## Home, the map, then the placement of the level in progress.
func _go_to_level() -> void:
	await press(_main.get_play_button(), "play")
	await press(_main.get_campaign().get_play_button(), "play the level")


func _win_first_level() -> void:
	await _go_to_level()
	await fight()


func _level_up(id: String) -> void:
	var upgrade: MonsterScreen = await open_monster(id)
	await press(upgrade.get_level_button(), "level up " + id)


func _team_screen() -> void:
	await press(_main.get_home().get_team_button(), "team")


func _every_screen() -> void:
	for id: String in ["home", "grimoire", "shop", "events", "storyteller", "home"]:
		await tab(id)
	await press(_main.get_home().get_profile_button(), "profile")
	await back("leave the profile")
	await _team_screen()
	await back("leave the team")


func test_1_new_player_to_the_first_level_up() -> void:
	await open_game(_new_player())
	await _win_first_level()
	var id: String = state().get_team()[0]["monster_id"]
	var before: int = state().get_monster(id)["level"]
	await _level_up(id)
	assert_eq(state().get_monster(id)["level"], before + 1)


func test_2_the_captured_monster_is_in_the_team_screen() -> void:
	# The Thread of Fate one win short of the guarantee: the first level captures for sure.
	var data := _veteran().to_dict()
	var rules := CaptureRules.load_from(DataLoader.new())
	data["thread_of_fate"]["moss_toad"] = rules.guaranteed_at("common") - 1
	await open_game(PlayerState.from_dict(data))
	await _win_first_level()
	assert_true(state().owns("moss_toad"), "a capture")
	await _team_screen()
	var listed: Array = _main.get_placement().board.roster.map(
			func(unit: Dictionary) -> String: return unit["monster_id"])
	assert_has(listed, "moss_toad", "the new monster can be placed")


func test_3_level_up_awaken_relic_talent_then_every_screen() -> void:
	await open_game(_veteran(20))
	var upgrade: MonsterScreen = await open_monster("ember_fox")
	await press(upgrade.get_level_button(), "level up")
	await press(upgrade.get_awaken_button(), "awaken")
	await tap_show(upgrade, "the awakening")
	await press(upgrade.get_relic_slot(0), "relic slot")
	await press(upgrade.get_relic_panel().get_forge_button(), "forge")
	await tap_show(upgrade.get_relic_panel(), "the forge")
	await back("leave the relics")
	await press(upgrade.get_talent_node(1), "talent slot")
	await back("leave the talents")
	await back("leave the sheet")
	await _every_screen()


func test_4_saved_team_then_level_up_then_load() -> void:
	await open_game(_veteran())
	await _team_screen()
	var placement: PlacementScreen = _main.get_placement()
	await press(placement.get_saved_teams_button(), "my teams")
	await press(placement.get_saved_teams_sheet().get_card(0), "save in slot 1")
	await back("close my teams")
	await back("leave the team")
	await _level_up("ember_fox")
	await back("leave the sheet")
	await tab("home")
	await _team_screen()
	await press(placement.get_saved_teams_button(), "my teams")
	await press(placement.get_saved_teams_sheet().get_card(0), "load slot 1")


func test_5_claim_chest_quests_and_mail_then_totals() -> void:
	var data := _veteran().to_dict()
	data["campaign"]["stars"]["dunes_01"] = 3
	data["last_collected_at"] = NOW - 8 * 3600
	await open_game(PlayerState.from_dict(data))
	await press(_main.get_home().get_chest(), "claim the chest")
	await press(_main.get_home().get_quests_button(), "quests")
	var claim: Button = _main.get_dailies_screen().get_claim_all_button()
	if claim.is_visible_in_tree() and not claim.disabled:
		await press(claim, "claim all")
	await back("leave the quests")
	await press(_main.get_home().get_letter_button(), "mail")
	await press(_main.get_letter().get_close_button(), "close the mail")
	await _every_screen()


func test_6_quit_in_a_fight_and_in_a_level_up_then_reopen() -> void:
	await open_game(_veteran())
	var level: int = state().get_monster("ember_fox")["level"]
	await _go_to_level()
	await press(_main.get_placement().get_confirm_button(), "fight")
	quit_game()
	await open_game()
	assert_eq(state().get_monster("ember_fox")["level"], level)
	var upgrade: MonsterScreen = await open_monster("ember_fox")
	# No step in between: the app is killed right after the level up.
	upgrade.get_level_button().long_pressed.emit()
	level = state().get_monster("ember_fox")["level"]
	quit_game()
	await open_game()
	assert_eq(state().get_monster("ember_fox")["level"], level)
	await _every_screen()
