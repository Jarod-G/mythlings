class_name MassSimulator
extends RefCounted
## Runs many fights without display and turns each into one CSV row (E9-1). Only the core computes
## anything: this reads a spec of matchups and seeds, calls CombatEngine and reads its C1 logs.
## Same spec and data → same rows. See README.md for the spec format and the columns.

const DEFAULT_MODE := "tower"
## Most units a side may have (C1).
const MAX_UNITS := CombatLogValidator.ROWS * CombatLogValidator.COLS - 1
const FIGHT_COLUMNS: Array[String] = [
	"matchup", "seed", "mode", "winner", "reason", "duration", "score", "player_team", "enemy_team",
]

## Why the last `run` stopped.
var errors: PackedStringArray = []

var _engine: CombatEngine


func _init(engine: CombatEngine) -> void:
	_engine = engine


static func load_from(loader: DataLoader) -> MassSimulator:
	return MassSimulator.new(CombatEngine.load_from(loader))


static func header() -> PackedStringArray:
	var columns := PackedStringArray(FIGHT_COLUMNS)
	for prefix: String in ["p", "e"]:
		for i in MAX_UNITS:
			columns.append("%s%d_damage" % [prefix, i])
	return columns


## Runs every matchup of `spec` with every seed, in order, and gives `write_row` the header then
## one row per fight. Stops at the first problem: returns false and fills `errors`.
func run(spec: Dictionary, write_row: Callable) -> bool:
	errors = PackedStringArray()
	var matchups: Variant = spec.get("matchups")
	if not matchups is Array or matchups.is_empty():
		errors.append("spec: \"matchups\" must be a non-empty array")
		return false
	write_row.call(header())
	for i in matchups.size():
		var matchup: Variant = matchups[i]
		if not matchup is Dictionary or not matchup.get("player") is Array \
				or not matchup.get("enemy") is Array:
			errors.append("matchup %d: needs \"player\" and \"enemy\" arrays" % i)
			return false
		var name: String = str(matchup.get("name", "matchup_%d" % i))
		var seeds := _seeds(matchup.get("seeds", spec.get("seeds")))
		if seeds.is_empty():
			errors.append("%s: \"seeds\" must be a non-empty array or {\"first\", \"count\" >= 1}" % name)
			return false
		for fight_seed in seeds:
			var input := {
				"version": CombatLogValidator.INPUT_VERSIONS.back(),
				"mode": matchup.get("mode", DEFAULT_MODE),
				"seed": fight_seed,
				"teams": {"player": matchup["player"], "enemy": matchup["enemy"]},
			}
			var combat_log := _engine.simulate(input)
			if combat_log.is_empty():
				for error in _engine.errors:
					errors.append("%s: %s" % [name, error])
				return false
			write_row.call(_row(name, input, combat_log))
	return true


## One CSV line, fields quoted only when needed.
static func csv_line(fields: PackedStringArray) -> String:
	var quoted := PackedStringArray()
	for field in fields:
		if field.contains(",") or field.contains("\"") or field.contains("\n"):
			field = "\"%s\"" % field.replace("\"", "\"\"")
		quoted.append(field)
	return ",".join(quoted)


## The damage each unit removed from others, HP and shields, overkill excluded: uid -> int.
static func damage_dealt(events: Array) -> Dictionary:
	var hp := {}
	var dealt := {}
	for event: Dictionary in events:
		match event["type"]:
			"spawn":
				hp[event["actor"]["uid"]] = int(event["hp"])
				dealt[event["actor"]["uid"]] = 0
			"heal":
				hp[event["targets"][0]["uid"]] = int(event["hp"])
			"damage":
				var target: String = event["targets"][0]["uid"]
				var removed: int = hp[target] - int(event["hp"]) + int(event["absorbed"])
				hp[target] = int(event["hp"])
				if event["actor"] != null:
					dealt[event["actor"]["uid"]] += removed
	return dealt


static func _seeds(spec: Variant) -> Array[int]:
	var seeds: Array[int] = []
	if spec is Array:
		for value: Variant in spec:
			if not (value is int or value is float):
				return []
			seeds.append(int(value))
	elif spec is Dictionary and spec.has("first") and spec.has("count"):
		for i in int(spec["count"]):
			seeds.append(int(spec["first"]) + i)
	return seeds


## "id@level:row.col[order=value]" per unit, in uid order, joined with "|".
static func _team(units: Array) -> String:
	var parts := PackedStringArray()
	for unit: Dictionary in units:
		var text := "%s@%d:%d.%d" % [unit["monster_id"], unit["level"], unit["row"], unit["col"]]
		var orders: Dictionary = unit.get("orders", {})
		if not orders.is_empty():
			var chosen := PackedStringArray()
			for key: String in orders:
				chosen.append("%s=%s" % [key, orders[key]])
			text += "[%s]" % ";".join(chosen)
		parts.append(text)
	return "|".join(parts)


func _row(name: String, input: Dictionary, combat_log: Dictionary) -> PackedStringArray:
	var end: Dictionary = combat_log["events"][-1]
	var row := PackedStringArray([
		name, str(input["seed"]), str(input["mode"]), str(end["winner"]), str(end["reason"]),
		String.num(end["duration"], 4), str(int(end["score"])) if end.has("score") else "",
		_team(input["teams"]["player"]), _team(input["teams"]["enemy"]),
	])
	var dealt := damage_dealt(combat_log["events"])
	for prefix: String in ["p", "e"]:
		for i in MAX_UNITS:
			var uid := "%s%d" % [prefix, i]
			row.append(str(dealt[uid]) if dealt.has(uid) else "")
	return row
