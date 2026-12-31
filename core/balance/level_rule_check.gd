class_name LevelRuleCheck
extends RefCounted
## What a level rule must ask (#1041): with the reference team of the region at the level the fight
## has without the rule, the default placement loses and `WINS_WANTED` others win.

const WINS_WANTED := 3
## The first level of each rule teaches it: many placements win.
const WINS_TO_TEACH := 30
## Team a player plausibly has in each region, in the default placement: front row then back row.
const TEAMS := {
	"amber_dunes": ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad", "tupilaq"],
	"deep_archipelago": ["ember_fox", "granite_ram", "scarab_ward", "lantern_wisp", "dvergr_smith"],
	"forest_lanterns": ["draugr_warrior", "tanuki_drummer", "abyss_scylla", "aurora_spirit", "tide_sprite"],
	"granite_forges": ["draugr_warrior", "tanuki_drummer", "abyss_scylla", "yuki_onna", "tide_sprite"],
}

var _campaign: Campaign
var _engine: CombatEngine
var _raw := {}  # campaign_levels rows
var _rules := {}


func _init(loader: DataLoader, tables: Dictionary) -> void:
	_campaign = Campaign.new(loader, tables)
	_engine = CombatEngine.new(loader, tables)
	_raw = tables["campaign_levels"]
	_rules = tables["level_rules"]


static func load_from(loader: DataLoader) -> LevelRuleCheck:
	var tables := {}
	for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES:
		tables[table] = loader.load_table(table)
	turn_on(tables)
	return LevelRuleCheck.new(loader, tables)


## The rules as the players will have them, even while `level_rules_on` is 0.
static func turn_on(tables: Dictionary) -> void:
	tables["balance"][Campaign.RULES_ON_ID]["value"] = 1.0


func level_ids() -> PackedStringArray:
	return PackedStringArray(_rules.keys())


func enemy_level(level_id: String) -> int:
	return _rules[level_id]["enemy_level"]


## True for the first level of its rule.
func teaches(level_id: String) -> bool:
	for id: String in _campaign.level_ids():
		if _rules.has(id) and _rules[id]["rule"] == _rules[level_id]["rule"]:
			return id == level_id
	return false


## {ok, default_wins, wins (other winning placements, counted up to the number wanted)} with the
## enemies at `foe_level`.
func check(level_id: String, foe_level: int) -> Dictionary:
	var data := _campaign.level(level_id)
	var team: Array = TEAMS[data["region"]]
	var size: int = mini(team.size(), data["rule_value"]) if data["rule"] == "bridge" else team.size()
	var cells := Grid.all_cells()
	var defaults := []
	for i in size:
		defaults.append(i)
	var default_wins := _wins(data, team, defaults, cells, foe_level)
	var wanted := WINS_TO_TEACH if teaches(level_id) else WINS_WANTED
	var wins := 0
	if not default_wins:
		# Every choice of monsters and cells, in a fixed order.
		var pending := [[[], []]]
		while not pending.is_empty() and wins < wanted:
			var next: Array = pending.pop_back()
			var members: Array = next[0]
			var places: Array = next[1]
			if members.size() == size:
				if not (members == defaults and places == cells.slice(0, size)) \
						and _wins(data, team, members, places, foe_level):
					wins += 1
				continue
			var after: int = members.back() if not members.is_empty() else -1
			for member in range(after + 1, team.size()):
				for cell: Vector2i in cells:
					if not cell in places:
						pending.append([members + [member], places + [cell]])
	return {"ok": not default_wins and wins >= wanted, "default_wins": default_wins, "wins": wins}


## The highest enemy level, not above the one without the rule, that passes `check`; 0 if none.
func search(level_id: String) -> int:
	for foe_level in range(_raw[level_id]["enemy_level"], 0, -1):
		if check(level_id, foe_level)["ok"]:
			return foe_level
	return 0


func _wins(data: Dictionary, team: Array, members: Array, cells: Array, foe_level: int) -> bool:
	var player := []
	for i in members.size():
		player.append({"monster_id": team[members[i]], "level": int(_raw[data["id"]]["enemy_level"]),
				"row": cells[i].y, "col": cells[i].x})
	var enemy := []
	for spec: Dictionary in data["enemies"]:
		var unit := spec.duplicate()
		unit["level"] = foe_level
		enemy.append(unit)
	var combat_log := _engine.simulate({"version": CombatLogValidator.RULE_VERSION, "mode": "tower",
			"seed": 1, "teams": {"player": player, "enemy": enemy},
			"rule": {"id": data["rule"], "value": data["rule_value"]}})
	return combat_log["events"].back()["winner"] == "player"
