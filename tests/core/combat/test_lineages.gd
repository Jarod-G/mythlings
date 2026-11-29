extends GutTest
## E1-7: lineage synergies at 2 and 4 (GDD §4), tested with 1 to 4 monsters of each lineage.
## Every monster here is flame with 200 ATK and 0 DEF, so a plain hit deals exactly 200.

const FIXTURES := "res://tests/fixtures/combat/engine/"
const CELLS := [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1]]

var loader: DataLoader


func before_each() -> void:
	loader = DataLoader.new()


func _monster(id: String, lineage: String, hp: int, passive: String) -> Dictionary:
	return {"id": id, "element": "flame", "rarity": "common", "lineage": lineage, "role": "blade",
			"hp": hp, "atk": 200, "def": 0, "spd": 100, "passive_id": passive, "ultimate_id": "ult"}


## Effects as [skill_id, trigger, type, side, shape, value, duration]. One monster per lineage,
## named after it, plus `<lineage>_medic` (heals on attack) and `stunner` (stuns everyone at start).
func _engine(effects: Array, hp := 2000) -> CombatEngine:
	var monsters := {"stunner": _monster("stunner", "drac", hp, "stun_all")}
	for lineage in MonsterDef.LINEAGES:
		monsters[lineage] = _monster(lineage, lineage, hp, "passive")
		monsters[lineage + "_medic"] = _monster(lineage + "_medic", lineage, hp, "medic")
	var skills := {}
	for id: String in ["passive", "medic", "stun_all"]:
		skills[id] = {"id": id, "kind": "passive", "side": "ally", "shape": "self"}
	skills["ult"] = {"id": "ult", "kind": "ultimate", "side": "enemy", "shape": "single"}
	var rows := {}
	for i in effects.size():
		var e: Array = effects[i]
		rows["effect_%d" % i] = {"id": "effect_%d" % i, "skill_id": e[0], "trigger": e[1], "type": e[2],
				"side": e[3], "shape": e[4], "value": float(e[5]), "duration": float(e[6])}
	return CombatEngine.new(loader, {
		"monsters": monsters, "skills": skills, "skill_effects": rows,
		"balance": loader.parse_file(FIXTURES + "balance.csv", DataLoader.SCHEMAS["balance"]),
		"lineages": loader.load_table("lineages"),
	})


## `count` monsters `member`, completed to 5 with one monster of other lineages (no bonus).
func _team(member: String, count: int) -> Array:
	var ids: Array = []
	for i in count:
		ids.append(member)
	for lineage in MonsterDef.LINEAGES:
		if ids.size() < 5 and not member.begins_with(lineage):
			ids.append(lineage)
	return ids


func _units(ids: Array) -> Array:
	var units := []
	for i in ids.size():
		units.append({"monster_id": ids[i], "level": 1, "row": CELLS[i][0], "col": CELLS[i][1]})
	return units


func _fight(player: Array, enemy: Array, effects: Array = [], hp := 2000) -> Array:
	var input := {"version": 1, "mode": "tower", "seed": 7,
			"teams": {"player": _units(player), "enemy": _units(enemy)}}
	var engine := _engine(effects, hp)
	var combat_log := engine.simulate(input)
	assert_eq(loader.errors, PackedStringArray(), "data errors")
	assert_eq(engine.errors, PackedStringArray(), "engine errors")
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray(), "C1 violations")
	return combat_log.get("events", [])


## Five different lineages: no synergy on that side.
func _plain() -> Array:
	return _team("totem_beast", 1)


func _of(events: Array, type: String, cause := "") -> Array:
	return events.filter(func(e: Dictionary) -> bool:
		return e["type"] == type and (cause == "" or e.get("cause") == cause))


## True when the event's actor is one of the first `count` player units.
func _by_member(event: Dictionary, count: int) -> bool:
	return event["actor"] != null and event["actor"]["side"] == "player" \
			and int(event["actor"]["uid"].substr(1)) < count


func _first_hit_by(events: Array, uid: String) -> int:
	for event: Dictionary in _of(events, "damage", "basic"):
		if event["actor"]["uid"] == uid:
			return event["amount"]
	return -1


# --- Totem Beasts ------------------------------------------------------------------------

func test_beasts_gain_attack_per_living_beast_up_to_the_cap() -> void:
	var expected := {1: 200, 2: 232, 3: 248, 4: 260}  # +8 % per Beast, capped at +30 %
	for count: int in expected:
		var events := _fight(_team("totem_beast", count), _plain())
		assert_eq(_first_hit_by(events, "p0"), expected[count], "%d beasts" % count)
		assert_eq(_first_hit_by(events, "p4"), 200, "no bonus outside the lineage")


func test_four_beasts_hit_the_same_target() -> void:
	for count: int in [1, 2, 3, 4]:
		var events := _fight(_team("totem_beast", count), _plain())
		var targets := {}
		var seen := 0
		for action: Dictionary in _of(events, "action"):
			if _by_member(action, count) and seen < count:
				targets[action["targets"][0]["uid"]] = true
				seen += 1
		if count == 4:
			assert_eq(targets.size(), 1, "%s" % [targets.keys()])
		elif count > 1:
			assert_gt(targets.size(), 1, "%d beasts" % count)


# --- Colossi ---------------------------------------------------------------------------

func test_colossi_start_with_a_shield_and_four_recharge_it_mid_fight() -> void:
	for count: int in [1, 2, 3, 4]:
		var shields := _of(_fight(_team("colossus", count), _plain(), [], 100000), "shield", "lineage")
		var start := shields.filter(func(e: Dictionary) -> bool: return e["t"] == 0.0)
		assert_eq(start.size(), count if count >= 2 else 0, "%d colossi" % count)
		for shield: Dictionary in start:
			assert_eq([shield["amount"], shield["actor"]], [15000, null])
		var later := shields.filter(func(e: Dictionary) -> bool: return e["t"] > 0.0)
		if count < 4:
			assert_eq(later, [], "%d colossi" % count)
			continue
		assert_gt(later.size(), 0)
		for shield: Dictionary in later:
			assert_eq([shield["t"], shield["shield"]], [30.0, 15000], "refilled at half time")


# --- Wandering Spirits ------------------------------------------------------------------

func test_spirits_cancel_the_first_hit_they_take() -> void:
	for count: int in [1, 2, 3, 4]:
		var events := _fight(_team("wandering_spirit", count), _plain())
		var first := {}
		for damage: Dictionary in _of(events, "damage"):
			var uid: String = damage["targets"][0]["uid"]
			if not first.has(uid):
				first[uid] = damage["amount"]
			else:
				assert_gt(damage["amount"], 0, "only the first hit is cancelled")
		for i in 5:
			if first.has("p%d" % i):
				var cancelled: bool = count >= 2 and i < count
				assert_eq(first["p%d" % i], 0 if cancelled else 200, "%d spirits, p%d" % [count, i])


func test_four_spirits_dodge_the_first_crowd_control() -> void:
	var effects := [["stun_all", "start", "stun", "enemy", "all", 0, 3.0]]
	var enemy := ["stunner", "totem_beast", "colossus", "sylph", "hollow"]
	for count: int in [1, 2, 3, 4]:
		var events := _fight(_team("wandering_spirit", count), enemy, effects)
		var stunned := _of(events, "status").filter(func(e: Dictionary) -> bool:
			return e["op"] == "apply" and e["targets"][0]["side"] == "player")
		assert_eq(stunned.size(), 1 if count == 4 else 5, "%d spirits" % count)


# --- Sylphs ----------------------------------------------------------------------------

const MEDIC := [["medic", "attack", "heal", "ally", "single", 0.5, 0]]


func test_sylph_heals_are_stronger_from_two() -> void:
	for count: int in [1, 2, 3, 4]:
		var events := _fight(_team("sylph_medic", count), _plain(), MEDIC)
		var amounts := _of(events, "heal", "passive").filter(
				func(e: Dictionary) -> bool: return _by_member(e, count)).map(
				func(e: Dictionary) -> int: return e["amount"])
		assert_eq(amounts.max(), 120 if count >= 2 else 100, "%d sylphs" % count)


func test_four_sylphs_turn_overheal_into_shields() -> void:
	for count: int in [1, 2, 3, 4]:
		var shields := _of(_fight(_team("sylph_medic", count), _plain(), MEDIC), "shield", "lineage")
		if count < 4:
			assert_eq(shields, [], "%d sylphs" % count)
			continue
		assert_gt(shields.size(), 0)
		for shield: Dictionary in shields:
			assert_true(_by_member(shield, count))
			assert_between(int(shield["amount"]), 1, 120)


# --- Dracs -----------------------------------------------------------------------------

func test_dracs_start_with_energy_and_four_get_a_cheaper_first_ultimate() -> void:
	for count: int in [1, 2, 3, 4]:
		var events := _fight(_team("drac", count), _plain(), [], 100000)
		var start := _of(events, "energy").filter(
				func(e: Dictionary) -> bool: return e["reason"] == "lineage")
		assert_eq(start.size(), count if count >= 2 else 0, "%d dracs" % count)
		for energy: Dictionary in start:
			assert_eq([energy["t"], energy["delta"]], [0.0, 30])
		var costs: Array = _of(events, "energy").filter(func(e: Dictionary) -> bool:
			return e["reason"] == "ultimate_cast" and e["targets"][0]["uid"] == "p0").map(
			func(e: Dictionary) -> int: return -e["delta"])
		assert_gt(costs.size(), 1)
		assert_eq([costs[0], costs[1]], [75 if count == 4 else 100, 100], "%d dracs" % count)


# --- Hollows ---------------------------------------------------------------------------

func test_hollows_steal_life_from_two() -> void:
	for count: int in [1, 2, 3, 4]:
		var heals := _of(_fight(_team("hollow", count), _plain()), "heal", "lineage")
		if count < 2:
			assert_eq(heals, [])
			continue
		assert_gt(heals.size(), 0, "%d hollows" % count)
		for heal: Dictionary in heals:
			assert_true(_by_member(heal, count))
			assert_eq(heal["actor"]["uid"], heal["targets"][0]["uid"])
		assert_eq(heals[0]["amount"], 20, "10 % of a 200 damage hit")


func test_four_hollows_weaken_enemy_heals_up_to_the_cap() -> void:
	var enemy := ["sylph_medic", "totem_beast", "colossus", "wandering_spirit", "drac"]
	for count: int in [1, 2, 3, 4]:
		var events := _fight(_team("hollow", count), enemy, MEDIC)
		var heals := _of(events, "heal", "passive").filter(
				func(e: Dictionary) -> bool: return e["actor"]["side"] == "enemy")
		# 4 Hollows x 10 %, capped at 30 %.
		assert_eq(heals[0]["amount"], 70 if count == 4 else 100, "%d hollows" % count)


# --- both sides, determinism, data -------------------------------------------------------

func test_the_enemy_side_gets_synergies_too() -> void:
	var events := _fight(_plain(), _team("colossus", 2))
	var shields := _of(events, "shield", "lineage")
	assert_eq(shields.map(func(e: Dictionary) -> String: return e["targets"][0]["uid"]), ["e0", "e1"])


func test_same_input_gives_the_same_log() -> void:
	var player := ["totem_beast", "totem_beast", "drac", "drac", "hollow"]
	var enemy := ["colossus", "colossus", "wandering_spirit", "wandering_spirit", "sylph"]
	assert_eq(JSON.stringify(_fight(player, enemy)), JSON.stringify(_fight(player, enemy)))


func test_every_lineage_has_a_bonus_at_2_and_at_4() -> void:
	var lineages := Lineages.new(loader, loader.load_table("lineages"))
	assert_eq(loader.errors, PackedStringArray())
	for lineage in MonsterDef.LINEAGES:
		assert_eq(lineages.bonuses(lineage, 1), {}, lineage)
		assert_gt(lineages.bonuses(lineage, 2).size(), 0, lineage)
		assert_gt(lineages.bonuses(lineage, 4).size(), lineages.bonuses(lineage, 2).size(), lineage)


func test_bad_rows_are_reported() -> void:
	var bad := {
		"lineage": {"lineage": "giant", "count": 2, "effect": "lifesteal", "value": 0.1},
		"effect": {"lineage": "drac", "count": 2, "effect": "fly", "value": 0.1},
		"count": {"lineage": "drac", "count": 0, "effect": "lifesteal", "value": 0.1},
		"value": {"lineage": "drac", "count": 2, "effect": "lifesteal", "value": 0.0},
	}
	for problem: String in bad:
		loader.errors.clear()
		var row: Dictionary = bad[problem]
		row["id"] = "row"
		Lineages.new(loader, {"row": row})
		assert_eq(loader.errors.size(), 1, problem)
		assert_string_contains("".join(loader.errors), problem)
