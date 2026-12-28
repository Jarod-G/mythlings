class_name Fishing
extends RefCounted
## "Pêche dans la Brume" (E17-7, #659): a few casts a game day. Holding charges a gauge that goes up
## and down; the release position (per mille) against the shown target decides whether it bites.
## The fish is drawn from the player, the day and the cast (#966): its rarity odds grow with the
## fishing level, and a perfect release helps the rarest. Every catch pays and gives experience.
## Numbers come from the `side_fishing*.csv` files, progress lives in PlayerState (C3 §7 and §17).

# Day and gauge numbers are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const GAME_ID := "fishing"
const DAY_SECONDS := 86400
const GAUGE_MAX := 1000
## Catch tiers, best first; "" is a miss.
const TIERS: Array[String] = ["perfect", "good", "common"]
## Commonest first.
const RARITIES: Array[String] = ["common", "rare", "epic", "legendary"]
## Rarity chances are whole parts of this.
const CHANCE_TOTAL := 1000
const PARAMETERS: Array[String] = ["casts_per_day", "charge_ms", "target_min", "target_max",
		"perfect_half", "good_half", "common_half", "level_max", "xp_first", "xp_step",
		"perfect_boost"]

var _values := {}
var _catches := {}  # rarity -> [{id, currency, amount, page}]
var _rarities := {}  # rarity -> {chance_start, chance_max, xp}


## `values`, `catches` and `rarities` are the DataLoader "side_fishing", "side_fishing_catches" and
## "side_fishing_rarities" tables.
func _init(loader: DataLoader, values: Dictionary, catches: Dictionary,
		rarities: Dictionary) -> void:
	for id in PARAMETERS:
		if not values.has(id):
			loader.errors.append("side_fishing: missing value \"%s\"" % id)
		_values[id] = int(values.get(id, {}).get("value", 0))
	for row: Dictionary in catches.values():
		if not row["rarity"] in RARITIES or not row["currency"] in PlayerState.CURRENCIES \
				or row["amount"] <= 0:
			loader.errors.append("side_fishing_catches: invalid catch \"%s\"" % row["id"])
			continue
		_catches.get_or_add(row["rarity"], []).append(row.duplicate())
	var totals := [0, 0]
	for rarity in RARITIES:
		if not _catches.has(rarity):
			loader.errors.append("side_fishing_catches: no %s catch" % rarity)
		var row: Dictionary = rarities.get(rarity, {})
		if row.is_empty():
			loader.errors.append("side_fishing_rarities: missing %s" % rarity)
		_rarities[rarity] = {"chance_start": row.get("chance_start", 0),
				"chance_max": row.get("chance_max", 0), "xp": row.get("xp", 0)}
		totals[0] += _rarities[rarity]["chance_start"]
		totals[1] += _rarities[rarity]["chance_max"]
	if totals != [CHANCE_TOTAL, CHANCE_TOTAL]:
		loader.errors.append("side_fishing_rarities: chances must add up to %d" % CHANCE_TOTAL)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Fishing:
	return Fishing.new(loader, loader.load_table("side_fishing", data_dir),
			loader.load_table("side_fishing_catches", data_dir),
			loader.load_table("side_fishing_rarities", data_dir))


func level_max() -> int:
	return _values["level_max"]


## {level (1 to level_max), xp (into that level), needed (to the next, 0 at the highest)}.
func progress(state: PlayerState) -> Dictionary:
	var xp: int = state.get_fishing_log()["xp"]
	var level := 1
	while level < level_max():
		var needed := xp_to_next(level)
		if xp < needed:
			return {"level": level, "xp": xp, "needed": needed}
		xp -= needed
		level += 1
	return {"level": level, "xp": 0, "needed": 0}


func xp_to_next(level: int) -> int:
	return _values["xp_first"] + (level - 1) * _values["xp_step"]


## {rarity: chance out of CHANCE_TOTAL} of a catch at `level`, a straight line from level 1 to the
## highest; a perfect release raises epic and legendary, taken from common.
func chances(level: int, tier: String) -> Dictionary:
	var result := {}
	var steps: int = maxi(level_max() - 1, 1)
	var at := clampi(level - 1, 0, steps)
	for rarity in RARITIES.slice(1):
		var row: Dictionary = _rarities[rarity]
		var chance: float = row["chance_start"] \
				+ (row["chance_max"] - row["chance_start"]) * at / float(steps)
		if tier == "perfect" and rarity in ["epic", "legendary"]:
			chance *= _values["perfect_boost"] / 100.0
		result[rarity] = chance
	result["common"] = CHANCE_TOTAL - result["rare"] - result["epic"] - result["legendary"]
	return result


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


## The catch {id, tier, rarity, currency, amount, page} of that cast for this player at `level`,
## {} for a miss. The same inputs always give the same fish.
func catch_of(day: String, cast_index: int, tier: String, player_id: String,
		level: int) -> Dictionary:
	if not tier in TIERS:
		return {}
	var rng := Rng.new(hash("fishing|%s|%s|%d" % [player_id, day, cast_index]))
	var roll := rng.next_float() * CHANCE_TOTAL
	var odds := chances(level, tier)
	var rarity := "common"
	# The rarest first, so that a better chance never takes a rare fish away.
	var passed := 0.0
	for candidate: String in ["legendary", "epic", "rare"]:
		passed += odds[candidate]
		if roll < passed:
			rarity = candidate
			break
	var caught: Dictionary = rng.pick(_catches[rarity]).duplicate()
	caught["tier"] = tier
	return caught


## One cast released at `position` (0 to 1000) on the game day of `now`. Returns {errors, tier,
## catch, rewards, page (the Book page found for the first time, or ""), new_fish, level (the
## fishing level reached by this catch, or 0)}.
func cast(state: PlayerState, position: int, now: int, player_id := "") -> Dictionary:
	var entry := view(state, GameDay.of(now))
	var result := {"errors": PackedStringArray(), "tier": "", "catch": {}, "rewards": {},
			"page": "", "new_fish": false, "level": 0}
	if position < 0 or position > GAUGE_MAX:
		result["errors"].append("the gauge goes from 0 to %d" % GAUGE_MAX)
		return result
	if entry["casts_left"] <= 0:
		result["errors"].append("no cast left today")
		return result
	var index: int = casts_per_day() - entry["casts_left"]
	var tier := tier_of(entry["day"], index, position)
	var level: int = progress(state)["level"]
	var caught := catch_of(entry["day"], index, tier, player_id, level)
	var rewards := {}
	var pages := []
	var logged := {}
	var new_fish := false
	entry["casts_left"] -= 1
	if not caught.is_empty():
		entry["catches"].append(caught["id"])
		rewards[caught["currency"]] = caught["amount"]
		logged = {"id": caught["id"], "xp": _rarities[caught["rarity"]]["xp"]}
		new_fish = not state.get_fishing_log()["caught"].has(caught["id"])
		if caught["page"] != "":
			pages.append(caught["page"])
	var new_page: bool = not pages.is_empty() and not pages[0] in state.get_book_pages()
	result["errors"] = state.save_side_game(GAME_ID, entry, rewards, pages, now, logged)
	if not result["errors"].is_empty():
		return result
	result["tier"] = tier
	result["catch"] = caught
	result["rewards"] = rewards
	result["new_fish"] = new_fish
	var reached: int = progress(state)["level"]
	if reached > level:
		result["level"] = reached
	if new_page:
		result["page"] = pages[0]
	return result


static func _seed(day: String, cast_index: int, salt: int) -> int:
	var number := int(Time.get_unix_time_from_datetime_string(day)) / DAY_SECONDS
	return number * 1000 + cast_index * 10 + salt
