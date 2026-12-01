extends GutTest
## E6-13: the screens give the reference rank to the core, show the wind, and the cheaper level.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _state: PlayerState


func _open(level := 5, rank := 1) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	data["currencies"]["gold"] = 100000
	data["currencies"]["souls"] = 100000
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0,
				"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	data["campaign"]["stars"] = {"dunes_01": 3}
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var server := ServerState.new("http://localhost", "key", func(_a: Variant = null,
			_b: Variant = null, _c: Variant = null, _d: Variant = null) -> Dictionary: return {"status": 0, "body": ""})
	server._values["reference_rank"] = 30
	_main.server = server
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


func test_the_campaign_gets_the_reference_rank_and_shows_the_wind() -> void:
	await _open()
	_main.show_campaign()
	var screen: CampaignScreen = _main.get_campaign()
	assert_string_contains(screen.get_wind_text(), "2.5")
	var level := screen.get_campaign().level("dunes_01")
	screen.sweep("dunes_01")
	assert_eq(_state.get_currency("gold"), 100000 + roundi(level["gold"] * 2.5))


func test_the_well_gets_the_reference_rank_and_shows_the_wind() -> void:
	await _open()
	_main.show_tab("well")
	assert_string_contains(_main.get_well().get_wind_text(), "2.5")


func test_no_wind_without_a_gap() -> void:
	await _open(5, 30)
	_main.show_campaign()
	assert_eq(_main.get_campaign().get_wind_text(), "")


func test_the_monster_screen_shows_and_charges_the_cheaper_level() -> void:
	await _open(5, 30)
	var leveling := Leveling.load_from(DataLoader.new())
	var screen: MonsterScreen = load("res://scenes/monster/monster_screen.tscn").instantiate()
	add_child_autofree(screen)
	screen.setup(DataLoader.new())
	screen.clock = func() -> int: return NOW
	screen.cap_source = func() -> int: return 40
	screen.show_monster(MonsterCatalog.load_from(DataLoader.new()).get_def("ember_fox"), _state)
	var cheaper := leveling.gold_to_next(5, 40)
	assert_lt(cheaper, leveling.gold_to_next(5))
	assert_string_contains(screen.get_level_cost_text(), str(cheaper))
	screen.level_up()
	assert_eq(_state.get_currency("gold"), 100000 - cheaper)
