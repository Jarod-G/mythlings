class_name Dialogues
extends RefCounted
## The story dialogue (E3-4, GDD §3): `dialogues.csv` places each line before or after a campaign
## level, in file order, with its speaker ("storyteller" or a monster or enemy id). The text of a
## line is `dialogue.<id>.text`.
## Moments (E12-9): `before` (first try of a level, before placement), `after` (first win, before
## rewards), and three that frame a region: `chapter_intro` (its first level, before `before`),
## `titan_intro` (its guardian level, before `before`) and `chapter_end` (its last level, after
## `after`).

const OWN_TABLES: Array[String] = ["dialogues", "campaign_levels", "monsters", "enemies"]
const MOMENTS: Array[String] = ["chapter_intro", "titan_intro", "before", "after", "chapter_end"]
## The moments played together, in this order, when a level is first tried or first won.
const BEFORE_LEVEL: Array[String] = ["chapter_intro", "titan_intro", "before"]
const AFTER_WIN: Array[String] = ["after", "chapter_end"]
const STORYTELLER := "storyteller"

var _scenes := {}  # [level id, moment] -> lines
var _levels := {}  # level id -> {region, number}


## `tables` holds the DataLoader tables OWN_TABLES. Invalid lines go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var levels: Dictionary = tables.get("campaign_levels", {})
	var last_number := {}  # region -> number of its last level
	for level: Dictionary in levels.values():
		_levels[level["id"]] = {"region": level["region"], "number": level["number"]}
		last_number[level["region"]] = maxi(last_number.get(level["region"], 0), level["number"])
	for row: Dictionary in tables.get("dialogues", {}).values():
		var speaker: String = row["speaker"]
		var is_monster: bool = tables.get("monsters", {}).has(speaker) \
				or tables.get("enemies", {}).has(speaker)
		if not levels.has(row["level_id"]) or not row["moment"] in MOMENTS \
				or not (is_monster or speaker == STORYTELLER) \
				or not _fits(levels[row["level_id"]], row["moment"], last_number):
			loader.errors.append("dialogues: invalid line \"%s\"" % row["id"])
			continue
		var key := [row["level_id"], row["moment"]]
		if not _scenes.has(key):
			_scenes[key] = []
		_scenes[key].append({
			"speaker": speaker,
			"speaker_key": "%s.%s.name" % ["monster" if is_monster else "speaker", speaker],
			"text_key": "dialogue.%s.text" % row["id"],
		})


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


## The lines to show at `moment` (one of MOMENTS) of a level, [] when it has none:
## [{speaker, speaker_key, text_key}].
func scene(level_id: String, moment: String) -> Array:
	return _scenes.get([level_id, moment], []).duplicate(true)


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
					lines.append_array(scene(level_id, moment))
					if first == "":
						first = moment
			if not lines.is_empty():
				result.append({"level_id": level_id, "region": level["region"],
						"chapter": regions.size(), "number": level["number"], "after": after,
						"moment": first, "lines": lines})
	return result
