class_name CaptureRules
extends RefCounted
## Capture rates (E4-3, GDD §6), one `capture.csv` row per rarity: the chance per win, the Thread
## of Fate count that guarantees the capture, the fragments a duplicate gives, and the chance that a
## capture unlocks the rare colours of the monster. PlayerState applies them (`roll_capture`).

## The only rarity restricted to Guardian levels and Guardian floors of the Well (GDD §6).
const GUARDIAN_ONLY_RARITY := "legendary"

var _rows := {}  # rarity -> row
var _hunt: RareHunt


## `table` is the DataLoader "capture" table. Missing or invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for rarity in MonsterDef.RARITIES:
		if not table.has(rarity):
			loader.errors.append("capture: missing rarity \"%s\"" % rarity)
			continue
		var row: Dictionary = table[rarity].duplicate()
		if row["chance"] < 0.0 or row["chance"] > 1.0 or row["guaranteed_at"] < 1 \
				or row["duplicate_fragments"] < 0 \
				or row.get("rare_chance", 0.0) < 0.0 or row.get("rare_chance", 0.0) > 1.0:
			loader.errors.append("capture: invalid values for \"%s\"" % rarity)
			continue
		_rows[rarity] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> CaptureRules:
	var rules := CaptureRules.new(loader, loader.load_table("capture", data_dir))
	rules._hunt = RareHunt.load_from(loader, data_dir)
	return rules


## True when a win against a monster of `rarity` can capture it.
func can_drop(rarity: String, on_guardian: bool) -> bool:
	return _rows.has(rarity) and (on_guardian or rarity != GUARDIAN_ONLY_RARITY)


## Chance of capture per win, from 0 to 1.
func chance(rarity: String) -> float:
	return _rows[rarity]["chance"]


## Replaces the chance of `rarity` for this instance (event rates, tests).
func set_chance(rarity: String, value: float) -> void:
	_rows[rarity]["chance"] = clampf(value, 0.0, 1.0)


## Chance, from 0 to 1, that a capture unlocks the rare colours.
func rare_chance(rarity: String) -> float:
	return _rows[rarity].get("rare_chance", 0.0)


## `rare_chance` for `monster_id` at `now`: raised for the monster hunted that week.
func rare_chance_of(monster_id: String, rarity: String, now: int) -> float:
	var hunted := _hunt != null and _hunt.monster_of(now) == monster_id
	return minf(rare_chance(rarity) * (_hunt.multiplier() if hunted else 1.0), 1.0)


## Replaces the rare colours chance of `rarity` for this instance (tests).
func set_rare_chance(rarity: String, value: float) -> void:
	_rows[rarity]["rare_chance"] = clampf(value, 0.0, 1.0)


## The win, counted by the Thread of Fate, that captures for sure.
func guaranteed_at(rarity: String) -> int:
	return _rows[rarity]["guaranteed_at"]


func duplicate_fragments(rarity: String) -> int:
	return _rows[rarity]["duplicate_fragments"]
