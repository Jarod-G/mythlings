extends GutTest
## Friendship (#860, C3 §14): gains, daily cap and petting, hearts, save.

const NOW := 1796083200
const DAY := 86400
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _friendship: Friendship
var _campaign: Campaign
var _state: PlayerState


func before_all() -> void:
	var loader := DataLoader.new()
	_friendship = Friendship.load_from(loader)
	_campaign = Campaign.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


func before_each() -> void:
	_state = _new_state(0)


## Five monsters in the team, with `points` of friendship each.
func _new_state(points: int) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW, "rare_colours": false,
				"rare_shown": false}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
		if points > 0:
			data["friendship"]["points"][TEAM[i]] = points
	var state := PlayerState.from_dict(data)
	assert_not_null(state)
	return state


func test_a_fight_gives_every_fighter_its_points() -> void:
	assert_eq(_friendship.after_fight(_state, TEAM, true, 1, NOW), [])
	assert_eq(_friendship.progress(_state, "ember_fox")["points"], 10)
	_friendship.after_fight(_state, ["ember_fox", "not_owned"], false, 1, NOW)
	assert_eq(_friendship.progress(_state, "ember_fox")["points"], 13)
	assert_false(_state.get_friendship()["points"].has("not_owned"))


func test_the_fights_of_a_day_stop_at_the_cap_and_petting_adds_to_it() -> void:
	_friendship.after_fight(_state, TEAM, true, 30, NOW)
	assert_eq(_friendship.progress(_state, "ember_fox")["points"], 100)
	_friendship.after_fight(_state, TEAM, true, 1, NOW)
	_friendship.pet(_state, "ember_fox", NOW)
	_friendship.pet(_state, "ember_fox", NOW)
	assert_eq(_friendship.progress(_state, "ember_fox")["points"], 110)


func test_a_new_day_gives_again_and_an_earlier_day_does_not() -> void:
	_friendship.after_fight(_state, TEAM, true, 10, NOW)
	_friendship.pet(_state, "ember_fox", NOW)
	_friendship.after_fight(_state, TEAM, true, 1, NOW - DAY)
	assert_eq(_friendship.pet(_state, "ember_fox", NOW - DAY), [])
	assert_eq(_friendship.progress(_state, "ember_fox")["points"], 110, "the clock went back")
	_friendship.after_fight(_state, TEAM, true, 1, NOW + DAY)
	_friendship.pet(_state, "ember_fox", NOW + DAY)
	assert_eq(_friendship.progress(_state, "ember_fox")["points"], 130)


func test_hearts_and_what_they_open() -> void:
	var gained := _friendship.after_fight(_state, ["ember_fox"], true, 5, NOW)
	assert_eq(gained, [{"monster_id": "ember_fox", "heart": 1, "opens": "camp_fire"}])
	assert_eq(_friendship.progress(_state, "ember_fox"),
			{"points": 50, "current": 50, "next": 250})
	var close := _new_state(700)
	assert_eq(_friendship.hearts(close, "ember_fox"), 3)
	assert_eq(_friendship.opened(close, "ember_fox"),
			PackedStringArray(["camp_fire", "camp_wave", "page"]))
	assert_true(_friendship.has_new_page(close, "ember_fox"))
	_friendship.read_page(close, "ember_fox", NOW)
	assert_false(_friendship.has_new_page(close, "ember_fox"))
	assert_eq(_friendship.progress(_new_state(3000), "ember_fox")["next"], 0)


func test_a_won_level_a_lost_one_and_a_sweep_give_points() -> void:
	var won: Dictionary = _campaign.fight(_state, "dunes_01", Rng.new(1), NOW)
	assert_gt(won["stars"], 0)
	assert_eq(_friendship.progress(_state, "ember_fox")["points"], 10)
	var data := _state.to_dict()
	data["campaign"]["stars"]["dunes_01"] = 3
	var swept := PlayerState.from_dict(data)
	assert_eq(_campaign.sweep(swept, "dunes_01", GameDay.of(NOW), Rng.new(1), NOW)["errors"],
			PackedStringArray())
	assert_eq(_friendship.progress(swept, "ember_fox")["points"], 20)
	var weak := _state.to_dict()
	for id: String in TEAM:
		weak["monsters"][id]["level"] = 1
	for id in _campaign.level_ids():
		if id == "forges_20":
			break
		weak["campaign"]["stars"][id] = 1
	var lost := PlayerState.from_dict(weak)
	assert_eq(_campaign.fight(lost, "forges_20", Rng.new(1), NOW)["stars"], 0)
	assert_eq(_friendship.progress(lost, "ember_fox")["points"], 13)


func test_friendship_never_changes_a_fight() -> void:
	var near := _new_state(3000)
	assert_eq(_campaign.fight(_state, "dunes_01", Rng.new(7), NOW)["log"],
			_campaign.fight(near, "dunes_01", Rng.new(7), NOW)["log"])


func test_an_older_save_starts_with_none() -> void:
	var data: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://tests/fixtures/player/c3_v19_state.json"))
	var state := PlayerState.from_dict(data)
	assert_not_null(state)
	assert_eq(state.get_friendship(),
			{"points": {}, "day": "", "fight_points": {}, "petted": [], "pages_read": []})


func test_a_damaged_friendship_is_refused() -> void:
	for bad: Dictionary in [{"points": {"ember_fox": -1}}, {"petted": ["a", "a"]},
			{"day": "yesterday"}]:
		var data := _state.to_dict()
		data["friendship"].merge(bad, true)
		assert_null(PlayerState.from_dict(data))
