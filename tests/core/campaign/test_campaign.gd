extends GutTest
## E5-1: the campaign. 2 regions of 20 levels from data, level order, 0 to 3 stars, captures and
## rewards of a win, and the sweep of a 3-star level within the daily limit.

const NOW := 1796083200
const DAY := "2026-11-28"
## [monster_id, row, col]
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]
const FIRST := "dunes_01"

var loader: DataLoader
var campaign: Campaign
var state: PlayerState


func before_each() -> void:
	loader = DataLoader.new()
	campaign = Campaign.load_from(loader)
	state = _state(20)


## A player owning TEAM at `level`, saved as the team.
func _state(level: int) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": unit[0], "row": unit[1], "col": unit[2]})
	return PlayerState.from_dict(data)


func _with_stars(stars: Dictionary) -> void:
	var data := state.to_dict()
	data["campaign"]["stars"] = stars
	state = PlayerState.from_dict(data)


## The first `count` levels, each won with one star.
func _won(count: int) -> Dictionary:
	var stars := {}
	for i in count:
		stars[campaign.level_ids()[i]] = 1
	return stars


func _log(winner: String, player_deaths: int, enemy_deaths := 0) -> Dictionary:
	var events := []
	for i in player_deaths:
		events.append({"type": "death", "actor": {"side": "player", "uid": "p%d" % i}})
	for i in enemy_deaths:
		events.append({"type": "death", "actor": {"side": "enemy", "uid": "e%d" % i}})
	events.append({"type": "end", "actor": null, "winner": winner})
	return {"version": 1, "events": events}


# --- data --------------------------------------------------------------------------

func test_the_data_holds_four_regions_of_twenty_levels() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(campaign.regions(), PackedStringArray(["amber_dunes", "deep_archipelago", "forest_lanterns", "granite_forges"]))
	assert_eq(campaign.level_ids().size(), 80)
	for region in campaign.regions():
		var numbers := []
		for id in campaign.region_level_ids(region):
			numbers.append(campaign.level(id)["number"])
		assert_eq(numbers, range(1, 21), region)


func test_every_level_has_enemies_and_captures() -> void:
	for id in campaign.level_ids():
		var level := campaign.level(id)
		assert_between(level["enemies"].size(), 1, 5, id)
		assert_gt(level["captures"].size(), 0, id)
		assert_gt(level["gold"], 0, id)
		assert_gt(level["souls"], 0, id)


func test_legendaries_are_only_captured_on_guardian_levels() -> void:
	var catalog := MonsterCatalog.load_from(loader)
	for id in campaign.level_ids():
		var level := campaign.level(id)
		assert_eq(level["guardian"], level["number"] % 10 == 0, id)
		for monster_id: String in level["captures"]:
			if catalog.get_def(monster_id).rarity == "legendary":
				assert_true(level["guardian"], "%s: %s" % [id, monster_id])


func test_every_monster_can_be_captured_somewhere() -> void:
	var captured := {}
	for id in campaign.level_ids():
		for monster_id: String in campaign.level(id)["captures"]:
			captured[monster_id] = true
	assert_eq(captured.size(), MonsterCatalog.load_from(loader).ids().size())


func test_a_level_is_returned_as_a_copy() -> void:
	campaign.level(FIRST)["captures"].clear()
	assert_gt(campaign.level(FIRST)["captures"].size(), 0)
	assert_eq(campaign.level("nowhere"), {})


func test_bad_rows_are_reported_and_left_out() -> void:
	var good := {"id": "a_01", "region": "a", "number": 1, "guardian": false, "enemy_level": 1,
			"enemies": "ember_fox:0:0", "captures": "ember_fox", "gold": 1, "souls": 1}
	var bad := {
		"unknown enemy": {"enemies": "nobody:0:0"},
		"bad cell": {"enemies": "ember_fox:2:0"},
		"same cell": {"enemies": "ember_fox:0:0;granite_ram:0:0"},
		"no enemy": {"enemies": ""},
		"unknown capture": {"captures": "nobody"},
		"legendary outside a guardian": {"captures": "bennu_phoenix"},
		"level 0": {"enemy_level": 0},
	}
	for reason: String in bad:
		var errors := DataLoader.new()
		var row := good.duplicate()
		row.merge(bad[reason], true)
		var tables := {}
		for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES:
			tables[table] = errors.load_table(table)
		tables["campaign_levels"] = {"a_01": row}
		var broken := Campaign.new(errors, tables)
		assert_eq(broken.level_ids().size(), 0, reason)
		assert_gt(errors.errors.size(), 0, reason)


# --- progress ------------------------------------------------------------------------

func test_levels_open_one_after_the_other() -> void:
	var ids := campaign.level_ids()
	assert_true(campaign.is_unlocked(ids[0], state))
	assert_false(campaign.is_unlocked(ids[1], state))
	_with_stars(_won(1))
	assert_true(campaign.is_unlocked(ids[1], state))
	assert_false(campaign.is_unlocked(ids[2], state))
	assert_false(campaign.is_unlocked("nowhere", state))


func test_a_region_opens_after_the_previous_guardian() -> void:
	_with_stars(_won(19))
	assert_false(campaign.is_unlocked("archipelago_01", state))
	assert_eq(campaign.chapters_done(state), 0)
	_with_stars(_won(20))
	assert_true(campaign.is_unlocked("archipelago_01", state))
	assert_eq(campaign.chapters_done(state), 1)
	_with_stars(_won(40))
	assert_eq(campaign.chapters_done(state), 2)
	_with_stars(_won(60))
	assert_eq(campaign.chapters_done(state), 3)
	_with_stars(_won(80))
	assert_eq(campaign.chapters_done(state), 4)


func test_stars_count_the_ko_of_a_win() -> void:
	assert_eq(campaign.stars_for(_log("player", 0, 3)), 3)
	assert_eq(campaign.stars_for(_log("player", 1)), 2)
	assert_eq(campaign.stars_for(_log("player", 2)), 1)
	assert_eq(campaign.stars_for(_log("player", 4)), 1)
	assert_eq(campaign.stars_for(_log("enemy", 0)), 0)
	assert_eq(campaign.stars_for({}), 0)


# --- fights ----------------------------------------------------------------------------

func test_the_combat_input_takes_the_saved_team_and_the_level_enemies() -> void:
	var input := campaign.combat_input(FIRST, state, 7)
	assert_eq(CombatLogValidator.new().validate_input(input), PackedStringArray())
	assert_eq([input["mode"], input["seed"]], ["tower", 7])
	assert_eq(input["teams"]["player"][0]["level"], 20)
	assert_eq(input["teams"]["enemy"].size(), campaign.level(FIRST)["enemies"].size())
	assert_eq(input["teams"]["enemy"][0]["level"], campaign.level(FIRST)["enemy_level"])


func test_a_win_records_stars_rewards_and_captures_in_one_change() -> void:
	watch_signals(state)
	var result := campaign.fight(state, FIRST, Rng.new(1), NOW + 5)
	assert_eq(result["errors"], PackedStringArray())
	assert_eq(result["log"]["events"][-1]["winner"], "player")
	var level := campaign.level(FIRST)
	assert_between(result["stars"], 1, 3)
	assert_eq(state.get_level_stars(FIRST), result["stars"])
	assert_eq(state.get_currency("gold"), level["gold"])
	assert_eq(state.get_currency("souls"), level["souls"])
	assert_eq(result["captures"].size(), level["captures"].size())
	assert_gt(state.get_thread_of_fate(level["captures"][0])
			+ (1 if state.owns(level["captures"][0]) else 0), 0)
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(state.get_updated_at(), NOW + 5)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_the_same_seed_gives_the_same_fight_and_captures() -> void:
	var first := campaign.fight(state, FIRST, Rng.new(3), NOW)
	var other := _state(20)
	var second := campaign.fight(other, FIRST, Rng.new(3), NOW)
	assert_eq(second, first)
	assert_eq(other.to_dict(), state.to_dict())


func test_fewer_stars_never_replace_a_better_result() -> void:
	_with_stars({FIRST: 3})
	assert_true(state.record_level_stars(FIRST, 1, NOW))
	assert_eq(state.get_level_stars(FIRST), 3)


func test_a_defeat_gives_nothing() -> void:
	_with_stars(_won(39))
	state = _state(1)
	_with_stars(_won(39))
	var before := state.to_dict()
	var result := campaign.fight(state, "archipelago_20", Rng.new(1), NOW)
	assert_eq(result["errors"], PackedStringArray())
	assert_eq([result["stars"], result["captures"]], [0, []])
	var after := state.to_dict()
	# Only the friendship grows on a defeat (#860).
	for key: String in ["friendship", "updated_at"]:
		after.erase(key)
		before.erase(key)
	assert_eq(after, before)


func test_a_locked_level_or_an_incomplete_team_cannot_be_fought() -> void:
	assert_gt(campaign.fight(state, "dunes_02", Rng.new(1), NOW)["errors"].size(), 0)
	assert_gt(campaign.fight(state, "nowhere", Rng.new(1), NOW)["errors"].size(), 0)
	state.set_team(state.get_team().slice(0, 4), NOW)
	var before := state.to_dict()
	assert_gt(campaign.fight(state, FIRST, Rng.new(1), NOW)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)


# --- sweep ------------------------------------------------------------------------------

func test_only_a_three_star_level_can_be_swept() -> void:
	_with_stars({FIRST: 2})
	var before := state.to_dict()
	assert_gt(campaign.sweep(state, FIRST, DAY, Rng.new(1), NOW)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)
	assert_gt(campaign.sweep(state, "nowhere", DAY, Rng.new(1), NOW)["errors"].size(), 0)


func test_a_sweep_gives_the_rewards_of_a_win_at_once() -> void:
	_with_stars({FIRST: 3})
	watch_signals(state)
	var result := campaign.sweep(state, FIRST, DAY, Rng.new(1), NOW)
	assert_eq(result["errors"], PackedStringArray())
	var level := campaign.level(FIRST)
	assert_eq(state.get_currency("gold"), level["gold"])
	assert_eq(state.get_currency("souls"), level["souls"])
	assert_eq(result["captures"].size(), level["captures"].size())
	assert_eq(state.get_sweeps_used(DAY), 1)
	assert_signal_emit_count(state, "changed", 1)


func test_sweeps_stop_at_the_daily_limit_and_come_back_the_next_day() -> void:
	_with_stars({FIRST: 3})
	assert_eq(campaign.sweeps_left(state, DAY), 30)
	for i in 30:
		assert_eq(campaign.sweep(state, FIRST, DAY, Rng.new(i), NOW)["errors"], PackedStringArray())
	assert_eq(campaign.sweeps_left(state, DAY), 0)
	var before := state.to_dict()
	assert_gt(campaign.sweep(state, FIRST, DAY, Rng.new(31), NOW)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)
	assert_eq(campaign.sweeps_left(state, "2026-11-29"), 30)
	assert_eq(campaign.sweep(state, FIRST, "2026-11-29", Rng.new(1), NOW)["errors"], PackedStringArray())
	assert_eq(state.get_sweeps_used("2026-11-29"), 1)


func test_a_sweep_needs_a_valid_day_and_a_team() -> void:
	_with_stars({FIRST: 3})
	assert_gt(campaign.sweep(state, FIRST, "", Rng.new(1), NOW)["errors"].size(), 0)
	state.set_team([], NOW)
	assert_gt(campaign.sweep(state, FIRST, DAY, Rng.new(1), NOW)["errors"].size(), 0)


# --- player state -------------------------------------------------------------------

func test_bad_progress_is_refused() -> void:
	var before := state.to_dict()
	assert_false(state.record_level_stars(FIRST, 0, NOW))
	assert_false(state.record_level_stars(FIRST, 4, NOW))
	assert_false(state.record_level_stars("Bad Id", 1, NOW))
	assert_false(state.count_sweep("tomorrow", NOW))
	assert_eq(state.to_dict(), before)


func test_a_batch_without_a_change_emits_nothing() -> void:
	watch_signals(state)
	state.batch(func() -> void: pass)
	assert_signal_emit_count(state, "changed", 0)
	state.add_currency("gold", 1, NOW)
	assert_signal_emit_count(state, "changed", 1)


func test_the_current_level_is_the_first_open_one_not_won() -> void:
	assert_eq(campaign.current_level(state), FIRST)
	_with_stars(_won(20))
	assert_eq(campaign.current_level(state), campaign.level_ids()[20])
	_with_stars(_won(40))
	assert_eq(campaign.current_level(state), campaign.level_ids()[40])
	_with_stars(_won(60))
	assert_eq(campaign.current_level(state), campaign.level_ids()[60])
	_with_stars(_won(80))
	assert_eq(campaign.current_level(state), campaign.level_ids()[79])


func test_the_lantern_forest_captures_its_six_yokai_and_ends_on_the_legendary() -> void:
	var yokai := ["pond_kappa", "jorogumo_weaver", "karasu_tengu", "stone_komainu", "yuki_onna", "kyubi_kitsune"]
	var caught := {}
	for id in campaign.region_level_ids("forest_lanterns"):
		for monster_id: String in campaign.level(id)["captures"]:
			caught[monster_id] = true
	for monster_id in yokai:
		assert_true(caught.has(monster_id), monster_id)
	assert_true("kyubi_kitsune" in campaign.level("forest_20")["captures"])


func test_the_granite_forges_capture_their_six_norse_monsters_and_end_on_the_legendary() -> void:
	var norse := ["stone_troll", "huginn_raven", "surtr_ember", "sleipnir_steed", "ratatoskr", "jormungandr_coil"]
	var caught := {}
	for id in campaign.region_level_ids("granite_forges"):
		for monster_id: String in campaign.level(id)["captures"]:
			caught[monster_id] = true
	for monster_id in norse:
		assert_true(caught.has(monster_id), monster_id)
	assert_eq(campaign.level("forges_20")["captures"].has("jormungandr_coil"), true)


func test_the_levels_left_in_a_region() -> void:
	assert_eq(campaign.levels_left("amber_dunes", state), 20)
	var data := state.to_dict()
	data["campaign"]["stars"] = _won(18)
	var later := PlayerState.from_dict(data)
	assert_eq(campaign.levels_left("amber_dunes", later), 2)
	assert_eq(campaign.levels_left("deep_archipelago", later), 20)
	assert_eq(campaign.levels_left("nowhere", later), 0)


# --- last Guardians (#871) ---------------------------------------------------------------

func test_the_last_blow_is_the_player_monster_of_the_last_enemy_death() -> void:
	var events := [
		{"type": "spawn", "actor": {"side": "player", "uid": "p0"}, "monster_id": "ember_fox"},
		{"type": "spawn", "actor": {"side": "player", "uid": "p1"}, "monster_id": "tupilaq"},
		{"type": "death", "actor": {"side": "enemy", "uid": "e0"}, "by": "p0"},
		{"type": "death", "actor": {"side": "enemy", "uid": "e1"}, "by": "p1"},
		{"type": "death", "actor": {"side": "player", "uid": "p0"}, "by": "e1"}]
	assert_eq(Campaign.last_blow({"events": events}), "tupilaq")
	for by: Variant in [null, "e0"]:
		events.append({"type": "death", "actor": {"side": "enemy", "uid": "e2"}, "by": by})
		assert_eq(Campaign.last_blow({"events": events}), "")


func test_the_first_win_over_a_last_guardian_is_dated_once() -> void:
	state = _state(60)
	_with_stars(_won(19))
	var result := campaign.fight(state, "dunes_20", Rng.new(1), NOW)
	assert_gt(result["stars"], 0)
	var win := state.get_guardian_win("amber_dunes")
	assert_eq(win, {"day": GameDay.of(NOW), "by": Campaign.last_blow(result["log"])})
	assert_ne(win["by"], "")
	campaign.fight(state, "dunes_20", Rng.new(2), NOW + 86400)
	assert_eq(state.get_guardian_win("amber_dunes"), win)


func test_an_older_win_or_another_level_records_nothing() -> void:
	state = _state(60)
	campaign.fight(state, FIRST, Rng.new(1), NOW)
	_with_stars(_won(20))
	campaign.fight(state, "dunes_20", Rng.new(1), NOW)
	assert_eq(state.get_guardian_win("amber_dunes"), {})


func test_preview_gains_are_what_a_win_gives() -> void:
	var first := campaign.preview_gains(FIRST, state)
	_with_stars({FIRST: 3})
	var again := campaign.preview_gains(FIRST, state)
	var swept := campaign.sweep(state, FIRST, DAY, Rng.new(1), NOW)
	assert_eq(again["gold"], swept["gold"])
	assert_eq(again["souls"], swept["souls"])
	assert_eq(again["xp"], swept["souls"])
	assert_gt(first["cloth"], again["cloth"])
