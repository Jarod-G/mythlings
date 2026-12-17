class_name Fishing
extends RefCounted
## "Pêche dans la Brume" (E17-7, #659): a few casts a game day. Holding charges a gauge that goes up
## and down; the release position (per mille) against the shown target decides the catch tier. Which
## item of the tier comes up is the same for everyone: seeded by day and cast index. Numbers come
## from `side_fishing.csv` and `side_fishing_catches.csv`, progress lives in PlayerState (C3 §7).

# Day and gauge numbers are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const GAME_ID := "fishing"
const DAY_SECONDS := 86400
const GAUGE_MAX := 1000
## Catch tiers, best first; "" is a miss.
const TIERS: Array[String] = ["perfect", "good", "common"]
const PARAMETERS: Array[String] = ["casts_per_day", "charge_ms", "target_min", "target_max",
		"perfect_half", "good_half", "common_half"]

var _values := {}
var _catches := {}  # tier -> [{id, currency, amount, page}]


## `values` and `catches` are the DataLoader "side_fishing" and "side_fishing_catches" tables.
func _init(loader: DataLoader, values: Dictionary, catches: Dictionary) -> void:
	for id in PARAMETERS:
		if not values.has(id):
			loader.errors.append("side_fishing: missing value \"%s\"" % id)
		_values[id] = int(values.get(id, {}).get("value", 0))
	for row: Dictionary in catches.values():
		if not row["tier"] in TIERS or not row["currency"] in PlayerState.CURRENCIES \
				or row["amount"] <= 0:
			loader.errors.append("side_fishing_catches: invalid catch \"%s\"" % row["id"])
			continue
		_catches.get_or_add(row["tier"], []).append(row.duplicate())
	for tier in TIERS:
		if not _catches.has(tier):
			loader.errors.append("side_fishing_catches: no %s catch" % tier)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Fishing:
	return Fishing.new(loader, loader.load_table("side_fishing", data_dir),
			loader.load_table("side_fishing_catches", data_dir))


func casts_per_day() -> int:
	return _values["casts_per_day"]


## Today's {day, casts_left, catches}; nothing is stored.
func view(state: PlayerState, day: String) -> Dictionary:
	var entry := state.get_side_game(GAME_ID)
	# A clock set back gives no new casts.
	if entry.is_empty() or day > entry["day"]:
		return {"day": day, "casts_left": casts_per_day(), "catches": []}
	return entry


## The gauge of cast `cast_index` (0 first) of `day`: {target, perfect_half, good_half,
## common_half (per mille around the target), charge_ms (empty to full)}.
func gauge(day: String, cast_index: int) -> Dictionary:
	var rng := Rng.new(_seed(day, cast_index, 0))
	return {"target": rng.int_range(_values["target_min"], _values["target_max"]),
			"perfect_half": _values["perfect_half"], "good_half": _values["good_half"],
			"common_half": _values["common_half"], "charge_ms": _values["charge_ms"]}


## Gauge position (per mille) after holding `hold_ms`: up to full, back down, and again.
func position_at(hold_ms: int) -> int:
	var charge: int = maxi(_values["charge_ms"], 1)
	var at := posmod(hold_ms, charge * 2)
	return mini(at, charge * 2 - at) * GAUGE_MAX / charge


## The tier of a release at `position` on the gauge of that cast, "" for a miss.
func tier_of(day: String, cast_index: int, position: int) -> String:
	var off := absi(position - gauge(day, cast_index)["target"])
	for tier in TIERS:
		if off <= _values[tier + "_half"]:
			return tier
	return ""


## The catch {id, tier, currency, amount, page} of `tier` for that cast, {} for a miss.
func catch_of(day: String, cast_index: int, tier: String) -> Dictionary:
	if not _catches.has(tier):
		return {}
	var rng := Rng.new(_seed(day, cast_index, 1 + TIERS.find(tier)))
	return rng.pick(_catches[tier]).duplicate()


## One cast released at `position` (0 to 1000) on the game day of `now`. Returns {errors, tier,
## catch, rewards, page (the Book page found for the first time, or "")}.
func cast(state: PlayerState, position: int, now: int) -> Dictionary:
	var entry := view(state, GameDay.of(now))
	var result := {"errors": PackedStringArray(), "tier": "", "catch": {}, "rewards": {},
			"page": ""}
	if position < 0 or position > GAUGE_MAX:
		result["errors"].append("the gauge goes from 0 to %d" % GAUGE_MAX)
		return result
	if entry["casts_left"] <= 0:
		result["errors"].append("no cast left today")
		return result
	var index: int = casts_per_day() - entry["casts_left"]
	var tier := tier_of(entry["day"], index, position)
	var caught := catch_of(entry["day"], index, tier)
	var rewards := {}
	var pages := []
	entry["casts_left"] -= 1
	if not caught.is_empty():
		entry["catches"].append(caught["id"])
		rewards[caught["currency"]] = caught["amount"]
		if caught["page"] != "":
			pages.append(caught["page"])
	var new_page: bool = not pages.is_empty() and not pages[0] in state.get_book_pages()
	result["errors"] = state.save_side_game(GAME_ID, entry, rewards, pages, now)
	if not result["errors"].is_empty():
		return result
	result["tier"] = tier
	result["catch"] = caught
	result["rewards"] = rewards
	if new_page:
		result["page"] = pages[0]
	return result


static func _seed(day: String, cast_index: int, salt: int) -> int:
	var number := int(Time.get_unix_time_from_datetime_string(day)) / DAY_SECONDS
	return number * 1000 + cast_index * 10 + salt
