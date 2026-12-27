class_name DefeatTips
extends RefCounted
## What the defeat result shows (E10): the power of the team against the power of the enemies,
## and two or three things the player can do. Reads the C1 input of the lost fight and never
## changes the state.

const LEVEL := "level"
const CRAFT := "craft"
const ELEMENT := "element"
## Fallbacks: advice that needs no resource, so that a defeat always has tips.
const TRAIN := "train"
const FRONT := "front"
const REPLAY := "replay"
const MIN_TIPS := 2
const GUARDIAN := "guardian"
## Under this share of the advised power, levelling is told as not quite enough (#916).
const SHORT_SHARE := 0.8

var _insight: TeamInsight
var _gear: StorytellerGear
var _catalog: MonsterCatalog


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> DefeatTips:
	var tips := DefeatTips.new()
	tips._insight = TeamInsight.load_from(loader, data_dir)
	tips._gear = StorytellerGear.load_from(loader, data_dir)
	tips._catalog = MonsterCatalog.load_from(loader, data_dir)
	return tips


## {team, recommended}: the power of the saved monsters that fought, gear included, and the power
## of the enemies they met.
func power(state: PlayerState, input: Dictionary) -> Dictionary:
	var teams: Dictionary = input["teams"]
	# Enemies come with a level only: no star, no relic.
	var enemies: Array = teams["enemy"].map(func(unit: Dictionary) -> Dictionary:
		return unit.merged({"stars": 0, "relics": [null, null]}))
	return {"team": _insight.team_power().of(state, teams["player"]),
			"recommended": _insight.team_power().of_units(enemies)}


static func still_short(team_power: int, recommended: int) -> bool:
	return team_power < recommended * SHORT_SHARE


## Each {kind, ...}: LEVEL and TRAIN {monster_id, level (the next one)}, CRAFT {model}, ELEMENT
## {monster_id, element}, FRONT, REPLAY. Fallbacks complete the list to two. `level_cap` is the server's, 0 if unknown.
func tips(state: PlayerState, input: Dictionary, level_cap := 0) -> Array:
	var result := []
	for tip: Dictionary in [_level_tip(state, input, level_cap), _craft_tip(state),
			_element_tip(state, input)]:
		if not tip.is_empty():
			result.append(tip)
	var fallbacks := [_front_tip(input), {"kind": REPLAY}]
	if result.all(func(tip: Dictionary) -> bool: return tip["kind"] != LEVEL):
		fallbacks.push_front(_train_tip(state, input, level_cap))
	for tip: Dictionary in fallbacks:
		if result.size() >= MIN_TIPS:
			break
		if not tip.is_empty():
			result.append(tip)
	return result


## The lowest of the team, even when its next level cannot be paid yet.
func _train_tip(state: PlayerState, input: Dictionary, level_cap: int) -> Dictionary:
	var best := {}
	for unit: Dictionary in input["teams"]["player"]:
		var id: String = unit["monster_id"]
		var level: int = state.get_monster(id).get("level", 0)
		if level == 0 or level >= _insight.level_cap(state, level_cap):
			continue
		if best.is_empty() or level + 1 < best["level"]:
			best = {"kind": TRAIN, "monster_id": id, "level": level + 1}
	return best


## When no guardian stands in the front row.
func _front_tip(input: Dictionary) -> Dictionary:
	for unit: Dictionary in input["teams"]["player"]:
		if unit["row"] == Grid.FRONT and _catalog.get_def(unit["monster_id"]).role == GUARDIAN:
			return {}
	return {"kind": FRONT}


## The lowest of the team that can level now.
func _level_tip(state: PlayerState, input: Dictionary, level_cap: int) -> Dictionary:
	var best := {}
	for unit: Dictionary in input["teams"]["player"]:
		var id: String = unit["monster_id"]
		if not "level" in _insight.available_actions(state, id, level_cap):
			continue
		var level: int = state.get_monster(id)["level"]
		if best.is_empty() or level + 1 < best["level"]:
			best = {"kind": LEVEL, "monster_id": id, "level": level + 1}
	return best


## The first item that can be crafted now for a slot with nothing worn.
func _craft_tip(state: PlayerState) -> Dictionary:
	var equipped := state.get_equipped()
	var owned_slots := {}
	for item: Dictionary in state.get_gear():
		owned_slots[_gear.slot_of(item["model"])] = true
	for model in _gear.models():
		var slot := _gear.slot_of(model)
		if equipped.get(slot) != null or owned_slots.has(slot):
			continue
		var copy := PlayerState.from_dict(state.to_dict())
		if _gear.craft(copy, model, copy.get_updated_at()).is_empty():
			return {"kind": CRAFT, "model": model}
	return {}


## The strongest owned monster left out whose element beats the most enemies, when none of the
## team has that element.
func _element_tip(state: PlayerState, input: Dictionary) -> Dictionary:
	var fielded := {}
	var elements := {}
	for unit: Dictionary in input["teams"]["player"]:
		fielded[unit["monster_id"]] = true
		elements[_catalog.get_def(unit["monster_id"]).element] = true
	var enemies: Array = input["teams"]["enemy"].map(
			func(unit: Dictionary) -> String: return _catalog.get_def(unit["monster_id"]).element)
	var best := {}
	var best_score := [0, 0]
	for id: String in state.get_monster_ids():
		if fielded.has(id) or not _catalog.has(id):
			continue
		var element := _catalog.get_def(id).element
		if elements.has(element):
			continue
		var beaten: Array = TypeChart.BEATS.get(element, [])
		var score := [enemies.filter(func(enemy: String) -> bool: return enemy in beaten).size(),
				_insight.power(state, id)]
		if score[0] > 0 and score > best_score:
			best_score = score
			best = {"kind": ELEMENT, "monster_id": id, "element": element}
	return best
