extends SceneTree
## What each gear effect is worth in real fights (#991), in per mille of team power:
##   godot --headless -s res://tools/balance/gear_values.gd [-- --fights=600]
## Random teams of five fight each other (3 fights in 4) or a boss, with and without one effect. The
## same fights against an enemy stronger by `STEP` per mille in every stat give the yardstick: an
## effect that wins back as much of the HP margin as the enemy gained is worth `STEP`.
## The values feed `balance.csv` `gear_power_*` and the numbers of `storyteller_gear.csv`.

const LEVEL := 30
const BOSS_LEVEL := 10
const STEP := 100
const BOSS_EVERY := 4

var _engine: CombatEngine
var _monsters: Array
var _bosses := []
var _fights := 600


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fights="):
			_fights = int(arg.trim_prefix("--fights="))
	var loader := DataLoader.new()
	_engine = CombatEngine.load_from(loader)
	_monsters = loader.load_table("monsters").keys()
	var enemies := loader.load_table("enemies")
	for id: String in enemies:
		if enemies[id]["is_boss"] and not id.begins_with("echo") and not id.ends_with("titan"):
			_bosses.append(id)
	var rules := StorytellerGear.load_from(loader)
	var base := _margin({})
	var harder := _margin({}, _flat(STEP))
	var yardstick := (base - harder) / STEP
	print("base margin %.3f, +%d enemy %.3f" % [base, STEP, harder])
	print("kind,id,tested,value_per_mille,weight")
	for model: String in rules.models():
		var parts := rules.item_parts(PlayerState.gear_key(model, "mythic", 10))
		var effect: String = parts["effect"]
		var bonus := {"main": {}, "unique": [{"effect": effect, "value": parts["value"]}]}
		_report("effect", effect, parts["value"], (_margin(bonus) - base) / yardstick)
	for stat: String in CombatLogValidator.STORYTELLER_STATS:
		_report("stat", stat, STEP, (_margin({"main": {stat: STEP}, "unique": []}) - base) / yardstick)
	quit(0)


func _report(kind: String, id: String, tested: int, value: float) -> void:
	print("%s,%s,%d,%.1f,%.3f" % [kind, id, tested, value, value / tested])


func _flat(value: int) -> Dictionary:
	return {"main": {"hp": value, "atk": value, "def": value, "spd": value}, "unique": []}


## Mean over the fights of the HP share left to the player minus the enemy's.
func _margin(player: Dictionary, enemy := {}) -> float:
	var total := 0.0
	for i in _fights:
		var rng := Rng.new(1000 + i)
		var boss := i % BOSS_EVERY == 0
		var teams := {"player": _team(rng), "enemy": []}
		if boss:
			teams["enemy"] = [{"monster_id": _bosses[i / BOSS_EVERY % _bosses.size()],
					"source": "enemies", "level": BOSS_LEVEL, "row": 0, "col": 1}]
		else:
			teams["enemy"] = _team(rng)
		var input := {"version": CombatLogValidator.STORYTELLER_VERSION, "mode": "tower",
				"seed": i, "teams": teams, "storyteller": {}}
		for side: Array in [["player", player], ["enemy", enemy]]:
			if not side[1].is_empty():
				input["storyteller"][side[0]] = side[1]
		var combat_log := _engine.simulate(input)
		if combat_log.is_empty():
			printerr("\n".join(_engine.errors))
			quit(1)
			return 0.0
		total += _left(combat_log["events"])
	return total / _fights


func _team(rng: Rng) -> Array:
	var pool := _monsters.duplicate()
	rng.shuffle(pool)
	var team := []
	for i in 5:
		team.append({"monster_id": pool[i], "level": LEVEL, "row": floori(i / 3.0), "col": i % 3})
	return team


static func _left(events: Array) -> float:
	var hp := {}
	var max_hp := {}
	for event: Dictionary in events:
		if event["type"] == "spawn":
			var ref := str(event["actor"])
			hp[ref] = event["hp"]
			max_hp[ref] = event["max_hp"]
		elif event["type"] in ["damage", "heal"]:
			hp[str(event["targets"][0])] = event["hp"]
		elif event["type"] == "death":
			hp[str(event["actor"])] = 0
	var sums := {"player": 0.0, "enemy": 0.0}
	var counts := {"player": 0, "enemy": 0}
	for ref: String in hp:
		var side := "player" if ref.contains("player") else "enemy"
		sums[side] += float(hp[ref]) / max_hp[ref]
		counts[side] += 1
	return sums["player"] / counts["player"] - sums["enemy"] / counts["enemy"]
