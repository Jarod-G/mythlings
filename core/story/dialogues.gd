class_name Dialogues
extends RefCounted
## The story dialogue (E3-4, GDD §3): `dialogues.csv` places each line before or after a campaign
## level, in file order, with its speaker ("storyteller" or a monster or enemy id, "" for the narrator).
## The text of a line is `dialogue.<id>.text`.
## Moments (E12-9): `before` (first try of a level, before placement), `after` (first win, before
## rewards), and three that frame a region: `chapter_intro` (its first level, before `before`),
## `titan_intro` (its guardian level, before `before`) and `chapter_end` (its last level, after
## `after`).
## A scene is made of steps (C2 §9): lines, stage directions and the player's choices. `steps` gives
## them all, `scene` only the plain lines.

const OWN_TABLES: Array[String] = ["dialogues", "campaign_levels", "monsters", "enemies"]
const MOMENTS: Array[String] = ["chapter_intro", "titan_intro", "before", "after", "chapter_end"]
## The moments played together, in this order, when a level is first tried or first won.
const BEFORE_LEVEL: Array[String] = ["chapter_intro", "titan_intro", "before"]
const AFTER_WIN: Array[String] = ["after", "chapter_end"]
const STORYTELLER := "storyteller"
## A voice without a name: its plate says "???".
const UNKNOWN := "unknown"
const LINE := "line"
const STAGE := "stage"
const CHOICE := "choice"
const SPOTS: Array[String] = ["left", "center", "right"]
const GAITS: Array[String] = ["jump", "steps", "slow", "fast"]
const BUBBLES: Array[String] = ["alert", "dots", "heart", "drop"]
const FIRES: Array[String] = ["normal", "low", "out"]
const EYES: Array[String] = ["open", "closed"]
const PLAIN_BACKDROPS: Array[String] = ["camp", "camp_low", "camp_out", "black"]
## The stage actions done by an actor; the others act on the scene itself.
const ACTOR_ACTIONS: Array[String] = ["enter", "move", "leave", "turn", "bow", "lean", "shake",
		"close_up", "grow", "shrink", "bubble", "shadow"]
const SCENE_ACTIONS: Array[String] = ["backdrop", "fire", "eyes", "mist", "quake", "light",
		"silence", "write", "people", "crackle"]
const SCALE_MIN := 1
const SCALE_MAX := 8
const SILENCE_MAX := 2.0
const SHADOWS: Array[String] = ["on", "off"]
const PEOPLE_MAX := 6
## Between two scenes played in a row.
const PAUSE_SECONDS := 1.0

var _scenes := {}  # [level id, moment] -> steps
var _levels := {}  # level id -> {region, number}


## `tables` holds the DataLoader tables OWN_TABLES. Invalid lines go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var levels: Dictionary = tables.get("campaign_levels", {})
	var last_number := {}  # region -> number of its last level
	for level: Dictionary in levels.values():
		_levels[level["id"]] = {"region": level["region"], "number": level["number"]}
		last_number[level["region"]] = maxi(last_number.get(level["region"], 0), level["number"])
	var regions := {}
	for level: Dictionary in levels.values():
		regions[level["region"]] = true
	# Per scene: its two-button choice seen, and the choice rows in a row so far.
	var choices := {}
	var streaks := {}
	for row: Dictionary in tables.get("dialogues", {}).values():
		var key := [row["level_id"], row["moment"]]
		var speaker: String = row["speaker"]
		var is_monster: bool = tables.get("monsters", {}).has(speaker) \
				or tables.get("enemies", {}).has(speaker)
		var is_actor := is_monster or speaker == STORYTELLER or speaker == UNKNOWN
		var kind: String = LINE if row.get("kind", "") == "" else row["kind"]
		var streak: int = streaks.get(key, 0) + 1 if kind == CHOICE else 0
		var valid: bool = levels.has(row["level_id"]) and row["moment"] in MOMENTS \
				and _fits(levels[row["level_id"]], row["moment"], last_number)
		match kind:
			LINE, CHOICE:
				valid = valid and (is_actor or (kind == LINE and speaker == "")) \
						and row.get("action", "") == "" and row.get("value", "") == ""
			STAGE:
				var action: String = row.get("action", "")
				valid = valid and _value_fits(action, row.get("value", ""), regions) \
						and (is_actor if action in ACTOR_ACTIONS else speaker == "")
			_:
				valid = false
		# A second two-button choice, or a third button.
		if valid and streak == 2:
			valid = not choices.has(key)
		valid = valid and streak <= 2
		if valid and row.get("answer", "") != "":
			valid = row.get("answer", "") in ["1", "2"] and choices.has(key) and kind != CHOICE
		if not valid:
			loader.errors.append("dialogues: invalid line \"%s\"" % row["id"])
			continue
		streaks[key] = streak
		if streak == 2:
			choices[key] = true
		if not _scenes.has(key):
			_scenes[key] = []
		var has_text := kind != STAGE
		_scenes[key].append({
			"kind": kind,
			"speaker": speaker,
			"speaker_key": "" if speaker == "" \
					else "%s.%s.name" % ["monster" if is_monster else "speaker", speaker],
			"text_key": "dialogue.%s.text" % row["id"] if has_text else "",
			"action": row.get("action", ""),
			"value": row.get("value", ""),
			"answer": int(row.get("answer", "")),
			"scene": scene_id(row["level_id"], row["moment"]),
			# Where a scene without a `backdrop` direction plays: the ground of its region.
			"backdrop": "ground_%s" % levels[row["level_id"]]["region"],
		})


## True when `value` is one that `action` (C2 §9) takes.
static func _value_fits(action: String, value: String, regions: Dictionary) -> bool:
	match action:
		"backdrop":
			return value in PLAIN_BACKDROPS \
					or (value.begins_with("ground_") and regions.has(value.trim_prefix("ground_").trim_suffix("_dark"))) \
					or (value.begins_with("picture:") and value != "picture:")
		"enter", "move":
			var parts := value.split(":")
			return parts.size() == 2 and parts[0] in SPOTS and parts[1] in GAITS
		"leave":
			return value in GAITS
		"grow", "shrink":
			return value.is_valid_int() and int(value) >= SCALE_MIN and int(value) <= SCALE_MAX
		"bubble":
			return value in BUBBLES
		"fire":
			return value in FIRES
		"shadow":
			return value in SHADOWS
		"people":
			return value.is_valid_int() and int(value) >= 0 and int(value) <= PEOPLE_MAX
		"eyes":
			return value in EYES
		"silence":
			return value.is_valid_float() and float(value) > 0.0 and float(value) <= SILENCE_MAX
	return (action in ACTOR_ACTIONS or action in SCENE_ACTIONS) and value == ""


## The id of a scene, under which its choice is saved.
static func scene_id(level_id: String, moment: String) -> String:
	return "%s_%s" % [level_id, moment]


## A region moment only sits on the level that frames the region.
static func _fits(level: Dictionary, moment: String, last_number: Dictionary) -> bool:
	match moment:
		"chapter_intro":
			return level["number"] == 1
		"titan_intro":
			return level["guardian"]
		"chapter_end":
			return level["number"] == last_number[level["region"]]
	return true


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Dialogues:
	var tables := {}
	for table: String in OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Dialogues.new(loader, tables)


## Every step of the scene at `moment` (one of MOMENTS) of a level, [] when it has none:
## [{kind, speaker, speaker_key, text_key, action, value, answer (0: any), scene, backdrop}].
func steps(level_id: String, moment: String) -> Array:
	return _scenes.get([level_id, moment], []).duplicate(true)


## The plain lines of the scene, without the answers to a choice:
## [{speaker, speaker_key, text_key, ...}].
func scene(level_id: String, moment: String) -> Array:
	return steps(level_id, moment).filter(func(step: Dictionary) -> bool:
		return step["kind"] == LINE and step["answer"] == 0)


## The scenes of the first region a player who won some of its levels had reached (#879), in story
## order, a short black between two. {steps, read: [[level_id, moment]]}. `is_won` is
## (level_id) -> bool.
func catch_up(level_ids: PackedStringArray, is_won: Callable) -> Dictionary:
	var all := []
	var read := []
	for level_id in level_ids:
		if _levels[level_id]["region"] != _levels[level_ids[0]]["region"] \
				or not is_won.call(level_id):
			continue
		for moment: String in BEFORE_LEVEL + AFTER_WIN:
			if scene(level_id, moment).is_empty():
				continue
			if not all.is_empty():
				all.append({"kind": STAGE, "speaker": "", "action": "silence",
						"value": str(PAUSE_SECONDS), "answer": 0, "scene": "pause_%d" % read.size(),
						"backdrop": "black"})
			all.append_array(steps(level_id, moment))
			read.append([level_id, moment])
	return {"steps": all, "read": read}


## The scenes already read, to read again from the Book, in the order of `level_ids`: a first try
## (`BEFORE_LEVEL`, `after` false) then a first win (`AFTER_WIN`), each with only its moments read.
## `is_seen` is (level_id, moment) -> bool. `moment` is the first moment read, `chapter` the
## region's rank in `level_ids` from 1. [{level_id, region, chapter, number, after, moment, lines}].
func read_scenes(level_ids: PackedStringArray, is_seen: Callable) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var regions: Array[String] = []
	for level_id in level_ids:
		var level: Dictionary = _levels[level_id]
		if not level["region"] in regions:
			regions.append(level["region"])
		for after: bool in [false, true]:
			var lines := []
			var first := ""
			for moment: String in AFTER_WIN if after else BEFORE_LEVEL:
				if is_seen.call(level_id, moment) and not scene(level_id, moment).is_empty():
					lines.append_array(steps(level_id, moment))
					if first == "":
						first = moment
			if not lines.is_empty():
				result.append({"level_id": level_id, "region": level["region"],
						"chapter": regions.size(), "number": level["number"], "after": after,
						"moment": first, "lines": lines})
	return result
