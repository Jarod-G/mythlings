class_name HiddenLinks
extends RefCounted
## Hidden links (E3-5, GDD §4), from `hidden_links.csv`: two monsters of the same myth standing
## adjacent (same row, next column) each start the fight with a shield. Their texts are
## `link.<id>.name` and `.lore`. The game never lists them: only the active ones of a team come out.
## Since C1 version 7 (#799) an active link also launches a duo (C1 §3.5); its effect rows are
## `duo_effects.csv` (columns of `skill_effects.csv`, `skill_id` = link id).

const CAP_ID := "link_bonus_cap"

var _rows := {}  # id -> row


## `table` is the DataLoader "hidden_links" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary, catalog: MonsterCatalog,
		balance: Dictionary) -> void:
	var cap: float = balance.get(CAP_ID, {}).get("value", 0.0)
	for id: String in table:
		var row: Dictionary = table[id]
		if not catalog.has(row["monster_a"]) or not catalog.has(row["monster_b"]) \
				or row["monster_a"] == row["monster_b"] or row["shield"] <= 0.0 \
				or row["shield"] > cap:
			loader.errors.append("hidden_links: invalid link \"%s\"" % id)
			continue
		_rows[id] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> HiddenLinks:
	return HiddenLinks.new(loader, loader.load_table("hidden_links", data_dir),
			MonsterCatalog.load_from(loader, data_dir), loader.load_table("balance", data_dir))


func ids() -> PackedStringArray:
	return PackedStringArray(_rows.keys())


## The links whose duo the player's side launched in `combat_log` (C3 §13).
static func seen_in(combat_log: Dictionary) -> Array:
	var result := []
	for event: Dictionary in combat_log.get("events", []):
		if event["type"] == "duo" and event["actor"]["side"] == "player" \
				and not event["link_id"] in result:
			result.append(event["link_id"])
	return result


## The duo effect rows of every link, read like the ultimate of a skill named after the link.
func duo_effects(loader: DataLoader, table: Dictionary) -> SkillEffects:
	var skills := {}
	for id: String in _rows:
		skills[id] = {"kind": "ultimate", "side": "", "shape": ""}
	return SkillEffects.new(loader, table, skills)


## [monster_a, monster_b] of a link of `ids()`.
func pair(id: String) -> PackedStringArray:
	return PackedStringArray([_rows[id]["monster_a"], _rows[id]["monster_b"]])


## The share of max HP each monster of link `id` starts with as a shield.
func shield(id: String) -> float:
	return _rows[id]["shield"]


## The links whose two monsters are both in `team` but not side by side: [{id, units}], shaped like
## `active`.
func separated(team: Array) -> Array:
	var side_by_side := active(team).map(func(link: Dictionary) -> String: return link["id"])
	var result := []
	for id: String in _rows:
		if id in side_by_side:
			continue
		var units := [-1, -1]
		for i in team.size():
			for side in 2:
				if team[i]["monster_id"] == _rows[id]["monster_a" if side == 0 else "monster_b"]:
					units[side] = i
		if not -1 in units:
			result.append({"id": id, "units": units})
	return result


## The active links of one side's `team` ([{monster_id, row, col}], C1 or C3 units):
## [{id, shield (share of max HP), units: [index of monster_a, index of monster_b]}].
func active(team: Array) -> Array:
	var result := []
	for id: String in _rows:
		var row: Dictionary = _rows[id]
		for a in team.size():
			for b in team.size():
				if team[a]["monster_id"] == row["monster_a"] \
						and team[b]["monster_id"] == row["monster_b"] \
						and int(team[a]["row"]) == int(team[b]["row"]) \
						and absi(int(team[a]["col"]) - int(team[b]["col"])) == 1:
					result.append({"id": id, "shield": row["shield"], "units": [a, b]})
	return result
