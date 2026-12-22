extends GutTest
## E13-1: the audit plays the real rules day by day.

const PROFILE := {"id": "regular", "minutes_per_day": 20, "collections_per_day": 2}

var _loader: DataLoader
var _audit: BalanceAudit


func before_each() -> void:
	_loader = DataLoader.new()
	_audit = BalanceAudit.load_audit(_loader)
	_audit.win_rate_runs = 3


func test_data_loads_without_errors() -> void:
	assert_eq(_loader.errors, PackedStringArray())


func test_a_run_reports_milestones_income_and_levels() -> void:
	var report := _audit.audit(PROFILE, 4)
	assert_eq(report["milestones"]["mode campaign"], 1)
	assert_gt(report["earned"]["gold"], 0)
	assert_between(report["spent"]["gold"], 1, report["earned"]["gold"])
	assert_gt(report["fights"], 0)
	var first: Dictionary = report["levels"]["dunes_01"]
	assert_between(first["win_rate"], 0.0, 1.0)
	assert_eq(first["tried_day"], 1)


func test_the_same_run_repeats() -> void:
	assert_eq(_audit.audit(PROFILE, 3), _audit.audit(PROFILE, 3))


func test_more_minutes_mean_more_fights() -> void:
	var short := _audit.audit({"id": "short", "minutes_per_day": 5, "collections_per_day": 1}, 3)
	var long := _audit.audit({"id": "long", "minutes_per_day": 45, "collections_per_day": 3}, 3)
	assert_gt(long["fights"] + long["sweeps"], short["fights"] + short["sweeps"])


func test_tuning_finds_an_enemy_level_for_each_level_tried() -> void:
	var easy := _audit.tune_levels(PROFILE, 1, 0.9, 0.9)
	var hard := _audit.tune_levels(PROFILE, 1, 0.2, 0.2)
	assert_has(easy, "dunes_01")
	for level_id: String in easy:
		assert_between(easy[level_id], 1, PlayerState.LEVEL_MAX, level_id)
		assert_gte(hard[level_id], easy[level_id], level_id)


## #737: every placement of five monsters on the six cells, and the share that wins.
func test_the_placement_test_tries_every_cell_and_gives_a_share() -> void:
	var placements := BalanceAudit.placements_of(5)
	assert_eq(placements.size(), 720)
	var state := PlayerState.new_game(BalanceAudit.START)
	StarterTeam.load_from(DataLoader.new()).grant(state, BalanceAudit.START)
	assert_between(_audit.placement_share("dunes_01", state), 0.9, 1.0, "the first level")
