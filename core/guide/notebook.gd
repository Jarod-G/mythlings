class_name Notebook
extends RefCounted
## "Ce que je sais" (#880), the notebook of the Book: the questions of the story, open or answered
## (`story_questions.csv`), and "La page 1", one line per legendary (`story_page.csv`). A scene is
## named `<level>_<moment>` (`Dialogues.scene_id`); `is_reached` is (level_id, moment) -> bool.

const OWN_TABLES: Array[String] = ["story_questions", "story_page", "monsters", "campaign_levels"]
## The chapter of the campaign whose end opens the notebook.
const OPENS_AFTER_CHAPTER := 1

var _questions: Array = []
var _lines: Array = []


## `tables` holds the DataLoader tables OWN_TABLES. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var levels: Dictionary = tables.get("campaign_levels", {})
	for row: Dictionary in tables.get("story_questions", {}).values():
		var opened := _split(row["opened_by"], levels)
		var answered := _split(row["answered_by"], levels)
		if opened.is_empty() or (answered.is_empty() and row["answered_by"] != ""):
			loader.errors.append("story_questions: unknown scene for \"%s\"" % row["id"])
			continue
		_questions.append({"id": row["id"], "season": row["season"], "opened": opened,
				"answered": answered})
	for row: Dictionary in tables.get("story_page", {}).values():
		if tables.get("monsters", {}).get(row["id"], {}).get("rarity") != "legendary":
			loader.errors.append("story_page: \"%s\" is not a legendary" % row["id"])
			continue
		_lines.append(row.duplicate())


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Notebook:
	var tables := {}
	for table: String in OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Notebook.new(loader, tables)


static func is_open(chapters_done: int) -> bool:
	return chapters_done >= OPENS_AFTER_CHAPTER


## The questions the story has opened, in file order: [{id, season, answered}].
func questions(is_reached: Callable) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for question: Dictionary in _questions:
		var answered: Array = question["answered"]
		var done := not answered.is_empty() and bool(is_reached.call(answered[0], answered[1]))
		if done or is_reached.call(question["opened"][0], question["opened"][1]):
			result.append({"id": question["id"], "season": question["season"], "answered": done})
	return result


## Every line of page 1, in file order: [{monster_id, season, owned, readable}]. A line is readable
## once its legendary is owned and its chapter finished; chapter 0 is not written yet. `owns` is
## (monster_id) -> bool.
func page_lines(owns: Callable, chapters_done: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for line: Dictionary in _lines:
		var owned: bool = owns.call(line["id"])
		var chapter: int = line["chapter"]
		result.append({"monster_id": line["id"], "season": line["season"], "owned": owned,
				"readable": owned and chapter > 0 and chapters_done >= chapter})
	return result


## One id per thing the notebook tells: a new one is a change to show with a "!".
static func news_ids(known: Array, lines: Array) -> PackedStringArray:
	var ids := PackedStringArray()
	for question: Dictionary in known:
		ids.append("%s:%s" % [question["id"], "answered" if question["answered"] else "open"])
	for line: Dictionary in lines:
		if line["owned"]:
			ids.append("%s:%s" % [line["monster_id"], "read" if line["readable"] else "blurred"])
	return ids


## The last answered question, "" when none is: what a summary line starts from.
static func last_answered(known: Array) -> String:
	var id := ""
	for question: Dictionary in known:
		if question["answered"]:
			id = question["id"]
	return id


## [level_id, moment] of a scene id, [] when it names none.
static func _split(scene: String, levels: Dictionary) -> Array:
	for moment: String in Dialogues.MOMENTS:
		var level_id := scene.trim_suffix("_" + moment)
		if level_id != scene and levels.has(level_id):
			return [level_id, moment]
	return []
