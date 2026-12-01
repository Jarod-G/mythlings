extends GutTest
## E9-2: win rate, impact and boss damage per monster from seeded random fights, and the monsters
## outside the accepted win rate range (GDD §7).

var loader: DataLoader


func before_each() -> void:
	loader = DataLoader.new()


func _tables() -> Dictionary:
	var tables := {}
	for table: String in CombatEngine.TABLES:
		tables[table] = loader.load_table(table)
	return tables


func _report(tables := {}) -> BalanceReport:
	return BalanceReport.new(loader, _tables() if tables.is_empty() else tables)


func _row(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows:
		if row["monster_id"] == id:
			return row
	return {}


func test_the_settings_come_from_data() -> void:
	var report := _report()
	assert_eq(loader.errors, PackedStringArray())
	assert_eq([report.win_rate_min, report.win_rate_max], [0.45, 0.55])
	assert_gt(report.matchups, 0)
	assert_gt(report.boss_runs, 0)
	assert_gt(report.level, 0)


func test_every_monster_gets_a_row() -> void:
	var report := _report()
	report.matchups = 30
	report.boss_runs = 20
	var rows := report.run(1)
	assert_eq(report.errors, PackedStringArray())
	assert_eq(rows.size(), 30)
	var games := 0
	for row: Dictionary in rows:
		games += row["games"]
		assert_between(row["win_rate"], 0.0, 1.0, row["monster_id"])
		assert_between(row["impact"], -1.0, 1.0, row["monster_id"])
		assert_gte(row["boss_damage"], 0.0, row["monster_id"])
	# Every matchup is played from both sides, with 5 monsters per team.
	assert_eq(games, 30 * 2 * 2 * 5)
	assert_gt(rows.map(func(r: Dictionary) -> float: return r["boss_damage"]).max(), 0.0)


func test_wins_and_losses_balance_out() -> void:
	var report := _report()
	report.matchups = 30
	report.boss_runs = 1
	var wins := 0.0
	var games := 0
	for row: Dictionary in report.run(2):
		wins += row["win_rate"] * row["games"]
		games += row["games"]
	assert_almost_eq(wins / games, 0.5, 0.0001)


func test_the_same_seed_gives_the_same_report() -> void:
	var texts: Array = []
	for i in 2:
		var report := _report()
		report.matchups = 15
		report.boss_runs = 10
		texts.append(report.to_csv(report.run(7)))
	assert_eq(texts[0], texts[1])
	var other := _report()
	other.matchups = 15
	other.boss_runs = 10
	assert_ne(other.to_csv(other.run(8)), texts[0])


func test_a_far_too_strong_monster_is_flagged() -> void:
	var tables := _tables()
	tables["monsters"]["ember_fox"] = tables["monsters"]["ember_fox"].duplicate()
	tables["monsters"]["ember_fox"]["atk"] = 5000
	var report := _report(tables)
	report.matchups = 60
	report.boss_runs = 30
	var rows := report.run(3)
	var fox := _row(rows, "ember_fox")
	assert_gt(fox["win_rate"], 0.7)
	assert_gt(fox["impact"], 0.2)
	assert_true(fox["outlier"])
	assert_has(Array(report.outliers(rows)), "ember_fox")


func test_outliers_follow_the_range() -> void:
	var report := _report()
	var rows := [
		{"monster_id": "low", "win_rate": 0.44, "outlier": true},
		{"monster_id": "fine", "win_rate": 0.5, "outlier": false},
	]
	assert_eq(report.outliers(rows), PackedStringArray(["low"]))
	assert_eq([report.is_outlier(0.449), report.is_outlier(0.45), report.is_outlier(0.55),
			report.is_outlier(0.551)], [true, false, false, true])


func test_the_csv_has_one_line_per_monster() -> void:
	var report := _report()
	report.matchups = 3
	report.boss_runs = 2
	var lines := report.to_csv(report.run(1)).strip_edges().split("\n")
	assert_eq(lines[0], "monster_id,games,win_rate,impact,boss_damage,outlier")
	assert_eq(lines.size(), 31)


func test_missing_settings_are_errors() -> void:
	var tables := _tables()
	tables["balance"] = tables["balance"].duplicate()
	tables["balance"].erase("report_matchups")
	_report(tables)
	assert_true(Array(loader.errors).any(
			func(e: String) -> bool: return e.contains("report_matchups")))
