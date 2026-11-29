extends GutTest
## The server refuses scores outside the `plausibility` limits of its migration (E6-2): the game's
## data must stay inside them.

const MIGRATION := "res://server/supabase/migrations/20261129220000_scores.sql"

var _limits: Dictionary


func before_all() -> void:
	var regex := RegEx.create_from_string(r"\('plausibility', '(\{[\s\S]*?\})'\)")
	var found := regex.search(FileAccess.get_file_as_string(MIGRATION))
	assert_not_null(found, "no plausibility limits in the migration")
	_limits = JSON.parse_string(found.get_string(1))


func test_every_monster_has_a_power_inside_the_limits() -> void:
	var loader := DataLoader.new()
	var tables := {}
	for table: String in ["monsters", "skills", "balance", "awakening", "relic_stats"]:
		tables[table] = loader.load_table(table)
	var power := TeamPower.new(loader, tables)
	var bounds: Dictionary = _limits["unit_power"]
	var stats: Array[String] = ["hp", "atk", "def", "spd"]
	for level: int in [PlayerState.LEVEL_MIN, PlayerState.LEVEL_MAX]:
		var low: float = bounds["min_base"] + bounds["min_per_level"] * (level - 1)
		var high: float = bounds["max_base"] + bounds["max_per_level"] * (level - 1)
		for id: String in MonsterCatalog.load_from(loader).ids():
			var unit := {"monster_id": id, "level": level, "stars": 0, "relics": [null, null]}
			assert_gte(float(power.of_units([unit])), low, "%s level %d" % [id, level])
			unit["stars"] = PlayerState.STARS_MAX
			for stat in stats:
				var relic := {"stat": stat, "plus": PlayerState.RELIC_PLUS_MAX}
				unit["relics"] = [relic, relic]
				assert_lte(float(power.of_units([unit])), high, "%s level %d" % [id, level])


func test_levels_floors_and_attempts_fit() -> void:
	var loader := DataLoader.new()
	var economy := loader.load_table("economy")
	var attempts: Dictionary = _limits["attempts_max"]
	assert_eq(int(_limits["level_max"]), PlayerState.LEVEL_MAX)
	assert_gte(int(_limits["well_floor_max"]), loader.load_table("well_floors").size())
	assert_gte(float(attempts["echo"]), float(economy["echo_daily_attempts"]["value"]))
	# A full stock at the start of the week, then six more days.
	var week: float = economy["titan_attempt_stock_max"]["value"] \
			+ 6 * economy["titan_daily_attempts"]["value"]
	assert_gte(float(attempts["titan_free"]), week)
	assert_gte(float(attempts["titan_balanced"]), week)
