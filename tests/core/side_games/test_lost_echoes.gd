extends GutTest
## E17-11: "Les Échos perdus" (#663).

# 2026-12-07 12:00 UTC, a Monday.
const MONDAY := 1796644800
const DAY := 86400
## Five elements, no legendary or epic.
const TEAM_IDS := ["ember_fox", "tide_sprite", "moss_toad", "granite_ram", "storm_hare"]

var _echoes: LostEchoes
var _catalog: MonsterCatalog
var _state: PlayerState


func before_all() -> void:
	var loader := DataLoader.new()
	_echoes = LostEchoes.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


func before_each() -> void:
	_state = _with_monsters(_catalog.ids(), PlayerState.LEVEL_MAX)


func _with_monsters(ids: Array, level: int) -> PlayerState:
	var data := PlayerState.new_game(MONDAY).to_dict()
	for id: String in ids:
		if not _catalog.get_def(id).is_boss:
			data["monsters"][id] = {"level": level, "stars": 5, "relics": [null, null],
					"talents": [null, null, null], "obtained_at": MONDAY}
	return PlayerState.from_dict(data)


func _week(now := MONDAY) -> String:
	return Titan.week_of(GameDay.of(now))


## A team of owned monsters the modifier of the week of `now` accepts.
func _team(now := MONDAY) -> Array:
	var modifier := _echoes.modifier_of(_week(now))
	var team := []
	var elements := {}
	for id: String in _catalog.ids():
		var definition := _catalog.get_def(id)
		if team.size() == 5 or definition.is_boss or definition.role == modifier["banned_role"] \
				or MonsterDef.RARITIES.find(definition.rarity) \
				> MonsterDef.RARITIES.find(modifier["max_rarity"]) \
				or (modifier["distinct_elements"] == 1 and elements.has(definition.element)):
			continue
		elements[definition.element] = true
		team.append({"monster_id": id, "row": team.size() / 3, "col": team.size() % 3})
	return team


func test_a_modifier_a_week_in_turn() -> void:
	var ids := {}
	for i in 4:
		var modifier := _echoes.modifier_of(_week(MONDAY + i * 7 * DAY))
		ids[modifier["id"]] = true
		assert_ne(tr(modifier["name_key"]), modifier["name_key"])
		assert_eq(_echoes.team_errors(_state, _team(MONDAY + i * 7 * DAY),
				_week(MONDAY + i * 7 * DAY)), PackedStringArray(), modifier["id"])
	assert_eq(ids.size(), 4)


func test_the_modifier_refuses_the_team() -> void:
	var wrong := {"humble": "fafnir_wyrm", "no_guardian": "granite_ram",
			"no_support": "tide_sprite", "all_elements": "sun_cobra"}
	for i in 4:
		var week := _week(MONDAY + i * 7 * DAY)
		var id: String = _echoes.modifier_of(week)["id"]
		var team := TEAM_IDS.duplicate()
		# A second flame monster for "one per element", else the forbidden one in a free seat.
		if not wrong[id] in team:
			team[4] = wrong[id]
		var placed := []
		for seat in team.size():
			placed.append({"monster_id": team[seat], "row": seat / 3, "col": seat % 3})
		assert_ne(_echoes.team_errors(_state, placed, week), PackedStringArray(), id)
	assert_ne(_echoes.team_errors(_state, _team().slice(0, 3), _week()), PackedStringArray())


func test_floors_are_climbed_in_order_and_pay_once() -> void:
	for number in range(1, _echoes.floor_count() + 1):
		var rewards: Dictionary = _echoes.floor_at(number)["rewards"]
		var before := {}
		for currency: String in rewards:
			before[currency] = _state.get_currency(currency)
		var result := _echoes.fight(_state, _team(), MONDAY)
		assert_eq(result["errors"], PackedStringArray())
		assert_eq([result["floor"], result["won"]], [number, true])
		for currency: String in rewards:
			assert_eq(_state.get_currency(currency), before[currency] + rewards[currency])
	assert_ne(_echoes.fight(_state, _team(), MONDAY)["errors"], PackedStringArray())


func test_a_defeat_keeps_the_floor_and_monday_resets_the_climb() -> void:
	var weak := _with_monsters(_catalog.ids(), 1)
	assert_true(_echoes.fight(_state, _team(), MONDAY)["won"])
	var data := weak.to_dict()
	data["side_games"] = {"lost_echoes": {"week": _week(), "floor": 9}}
	weak = PlayerState.from_dict(data)
	var lost := _echoes.fight(weak, _team(), MONDAY)
	assert_false(lost["won"])
	assert_eq(lost["rewards"], {})
	assert_eq(_echoes.view(weak, GameDay.of(MONDAY))["floor"], 9)
	assert_eq(_echoes.view(weak, GameDay.of(MONDAY + 7 * DAY))["floor"], 0)
	assert_eq(_echoes.view(weak, GameDay.of(MONDAY - 7 * DAY))["floor"], 9)


func test_banned_says_why_a_monster_stays_out() -> void:
	var week := "2026-W01"
	while _echoes.modifier_of(week)["banned_role"] != "guardian":
		week = "2026-W%02d" % (week.right(2).to_int() + 1)
	assert_eq(_echoes.banned("granite_ram", week), "role")
	assert_eq(_echoes.banned("ember_fox", week), "")
