class_name Dialogues
extends RefCounted
## The story dialogue (E3-4, GDD §3): `dialogues.csv` places each line before or after a campaign
## level, in file order, with its speaker ("storyteller" or a monster or enemy id). The text of a
## line is `dialogue.<id>.text`.

const OWN_TABLES: Array[String] = ["dialogues", "campaign_levels", "monsters", "enemies"]
const MOMENTS: Array[String] = ["before", "after"]
const STORYTELLER := "storyteller"

var _scenes := {}  # [level id, moment] -> lines


## `tables` holds the DataLoader tables OWN_TABLES. Invalid lines go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var levels: Dictionary = tables.get("campaign_levels", {})
	for row: Dictionary in tables.get("dialogues", {}).values():
		var speaker: String = row["speaker"]
		var is_monster: bool = tables.get("monsters", {}).has(speaker) \
				or tables.get("enemies", {}).has(speaker)
		if not levels.has(row["level_id"]) or not row["moment"] in MOMENTS \
				or not (is_monster or speaker == STORYTELLER):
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


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Dialogues:
	var tables := {}
	for table: String in OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Dialogues.new(loader, tables)


## The lines to show `moment` ("before" or "after") a level, [] when it has none:
## [{speaker, speaker_key, text_key}].
func scene(level_id: String, moment: String) -> Array:
	return _scenes.get([level_id, moment], []).duplicate(true)
