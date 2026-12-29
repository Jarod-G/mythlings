class_name Fishing
extends RefCounted
## "Pêche dans la Brume" (E17-7, #659): a few casts a game day. After a wait, the fish bites; the time
## the player takes to strike decides the tier (#967), too early or too late and it leaves. A hooked
## fish is then fought on the bar (#994, `FishingBar`): it pays only once landed.
## The fish is drawn from the player, the day and the cast (#966): its rarity odds grow with the
## fishing level, and a perfect strike helps the rarest. Every catch pays and gives experience.
## Numbers come from the `side_fishing*.csv` files and `economy.csv` `fishing_bar_*`, progress lives in PlayerState (C3 §7 and §17).

# Day numbers are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const GAME_ID := "fishing"
const DAY_SECONDS := 86400
## Catch tiers, best first; "" is a miss.
const TIERS: Array[String] = ["perfect", "good", "common"]
## Commonest first.
const RARITIES: Array[String] = ["common", "rare", "epic", "legendary"]
## Rarity chances are whole parts of this.
const CHANCE_TOTAL := 1000
const PARAMETERS: Array[String] = ["casts_per_day", "bite_min_ms", "bite_max_ms", "perfect_ms",
		"good_ms", "common_ms", "level_max", "xp_first", "xp_step", "perfect_boost"]
## `economy.csv` `fishing_bar_<id>`, one for all fish and one by rarity.
const BAR_PARAMETERS: Array[String] = ["gravity", "push", "grace", "level_zone", "start_perfect",
		"start_good", "start_common"]
const BAR_BY_RARITY: Array[String] = ["zone", "hold", "speed", "drain"]

var _values := {}
var _bar := {}  # id without "fishing_bar_" -> value
var _catches := {}  # rarity -> [{id, currency, amount, page}]
var _rarities := {}  # rarity -> {chance_start, chance_max, xp}


## `values`, `catches`, `rarities` and `economy` are the DataLoader "side_fishing",
## "side_fishing_catches", "side_fishing_rarities" and "economy" tables.
func _init(loader: DataLoader, values: Dictionary, catches: Dictionary,
		rarities: Dictionary, economy: Dictionary) -> void:
	for id in PARAMETERS:
		if not values.has(id):
			loader.errors.append("side_fishing: missing value \"%s\"" % id)
		_values[id] = int(values.get(id, {}).get("value", 0))
	var bar_ids := BAR_PARAMETERS.duplicate()
	for id in BAR_BY_RARITY:
		for rarity in RARITIES:
			bar_ids.append("%s_%s" % [id, rarity])
	for id: String in bar_ids:
		if not economy.has("fishing_bar_" + id):
			loader.errors.append("economy: missing value \"fishing_bar_%s\"" % id)
		_bar[id] = float(economy.get("fishing_bar_" + id, {}).get("value", 0.0))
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
			loader.load_table("side_fishing_rarities", data_dir),
			loader.load_table("economy", data_dir))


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
## highest; a perfect strike raises epic and legendary, taken from common.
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


## How long after the line lands the fish of that cast bites.
func bite_delay_ms(day: String, cast_index: int) -> int:
	return Rng.new(_seed(day, cast_index, 0)).int_range(
			_values["bite_min_ms"], _values["bite_max_ms"])


## The longest time after the bite that still catches.
func strike_window_ms() -> int:
	return _values["common_ms"]


## The tier of a strike `reaction_ms` after the bite, "" when too early (below 0) or too late.
func tier_of(reaction_ms: int) -> String:
	if reaction_ms < 0:
		return ""
	for tier in TIERS:
		if reaction_ms <= _values[tier + "_ms"]:
			return tier
	return ""


## Every fish {id, rarity}, the commonest first.
func catalogue() -> Array:
	var fish := []
	for rarity in RARITIES:
		for row: Dictionary in _catches[rarity]:
			fish.append({"id": row["id"], "rarity": rarity})
	return fish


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


## The zone of a fish of `rarity` at fishing `level`, a straight line up to `level_zone` more.
func zone_size(rarity: String, level: int) -> float:
	var steps: int = maxi(level_max() - 1, 1)
	return _bar["zone_" + rarity] * (1.0 + _bar["level_zone"] * clampi(level - 1, 0, steps) / steps)


## The fight for the fish of a `strike` result, the same for the same player, day and cast.
func bar(hooked: Dictionary) -> FishingBar:
	var rarity: String = hooked["catch"]["rarity"]
	return FishingBar.new({"gravity": _bar["gravity"], "push": _bar["push"],
			"grace": _bar["grace"], "zone": zone_size(rarity, hooked["fishing_level"]),
			"hold": _bar["hold_" + rarity], "speed": _bar["speed_" + rarity],
			"drain": _bar["drain_" + rarity], "start": _bar["start_" + hooked["tier"]]},
			hooked["seed"])


## {currency: expected amount} of a day of casts at `level`, all struck "good", when the share
## `win_rates[rarity]` of the hooked fish is landed.
func expected_daily(level: int, win_rates: Dictionary) -> Dictionary:
	var result := {}
	var odds := chances(level, "good")
	for rarity in RARITIES:
		var share: float = casts_per_day() * odds[rarity] / CHANCE_TOTAL * win_rates[rarity] \
				/ _catches[rarity].size()
		for row: Dictionary in _catches[rarity]:
			result[row["currency"]] = result.get(row["currency"], 0.0) + share * row["amount"]
	return result


## One cast struck `reaction_ms` after the bite (below 0: before it) on the game day of `now`: the cast
## is spent, hit or miss. Returns {errors, tier, catch (the hooked fish, not paid yet), fishing_level,
## seed (of its bar)}; `land` pays it.
func strike(state: PlayerState, reaction_ms: int, now: int, player_id := "") -> Dictionary:
	var entry := view(state, GameDay.of(now))
	var result := {"errors": PackedStringArray(), "tier": "", "catch": {}, "fishing_level": 1,
			"seed": 0}
	if entry["casts_left"] <= 0:
		result["errors"].append("no cast left today")
		return result
	var index: int = casts_per_day() - entry["casts_left"]
	var tier := tier_of(reaction_ms)
	var level: int = progress(state)["level"]
	var caught := catch_of(entry["day"], index, tier, player_id, level)
	entry["casts_left"] -= 1
	result["errors"] = state.save_side_game(GAME_ID, entry, {}, [], now, {})
	if not result["errors"].is_empty():
		return result
	result["tier"] = tier
	result["catch"] = caught
	result["fishing_level"] = level
	result["seed"] = hash("fishing bar|%s|%s|%d" % [player_id, entry["day"], index])
	return result


## Pays the fish of a `strike` result, once its bar is won. Returns {errors, tier, catch, rewards, xp,
## page (the Book page found for the first time, or ""), new_fish, level (the fishing level reached by
## this catch, or 0)}.
func land(state: PlayerState, hooked: Dictionary, now: int) -> Dictionary:
	var result := {"errors": PackedStringArray(), "tier": "", "catch": {}, "rewards": {},
			"xp": 0, "page": "", "new_fish": false, "level": 0}
	var caught: Dictionary = hooked.get("catch", {})
	if caught.is_empty() or hooked.get("landed", false):
		result["errors"].append("no fish on the line")
		return result
	var entry := view(state, GameDay.of(now))
	var level: int = progress(state)["level"]
	var rewards := {caught["currency"]: caught["amount"]}
	var logged := {"id": caught["id"], "xp": _rarities[caught["rarity"]]["xp"]}
	var new_fish: bool = not state.get_fishing_log()["caught"].has(caught["id"])
	var pages := [] if caught["page"] == "" else [caught["page"]]
	var new_page: bool = not pages.is_empty() and not pages[0] in state.get_book_pages()
	entry["catches"].append(caught["id"])
	result["errors"] = state.save_side_game(GAME_ID, entry, rewards, pages, now, logged)
	if not result["errors"].is_empty():
		return result
	hooked["landed"] = true
	result["tier"] = hooked["tier"]
	result["catch"] = caught
	result["rewards"] = rewards
	result["new_fish"] = new_fish
	result["xp"] = logged["xp"]
	var reached: int = progress(state)["level"]
	if reached > level:
		result["level"] = reached
	if new_page:
		result["page"] = pages[0]
	return result


static func _seed(day: String, cast_index: int, salt: int) -> int:
	var number := int(Time.get_unix_time_from_datetime_string(day)) / DAY_SECONDS
	return number * 1000 + cast_index * 10 + salt
