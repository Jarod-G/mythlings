extends GutTest
## E3-4: the dialogue of chapters 1 and 2, keys in `dialogues.csv`, French in `strings.csv`.

var loader: DataLoader
var dialogues: Dialogues
var campaign: Campaign


func before_all() -> void:
	loader = DataLoader.new()
	dialogues = Dialogues.load_from(loader)
	campaign = Campaign.load_from(loader)


func test_both_chapters_open_and_end_on_their_last_level() -> void:
	assert_eq(loader.errors, PackedStringArray())
	for region in campaign.regions():
		var ids := campaign.region_level_ids(region)
		for scene: Array in [[ids[0], "before"], [ids[ids.size() - 1], "before"],
				[ids[ids.size() - 1], "after"]]:
			assert_gt(dialogues.scene(scene[0], scene[1]).size(), 0, str(scene))


func test_a_scene_gives_its_lines_in_order_with_their_keys() -> void:
	var lines := dialogues.scene("dunes_10", "before")
	assert_eq(lines.map(func(line: Dictionary) -> String: return line["speaker_key"]).slice(0, 2),
			["monster.kodama_sprout.name", "speaker.storyteller.name"])
	assert_eq(lines[0]["text_key"], "dialogue.dunes_10_before_3.text")
	assert_eq(dialogues.scene("dunes_02", "before"), [])


func test_every_line_and_speaker_has_its_french_text() -> void:
	var text := FileAccess.get_file_as_string("res://data/i18n/strings.csv")
	for id in campaign.level_ids():
		for moment: String in Dialogues.MOMENTS:
			for line: Dictionary in dialogues.scene(id, moment):
				for key: String in [line["speaker_key"], line["text_key"]]:
					if key != "":  # the narrator has no name
						assert_string_contains(text, "\n%s," % key)


func test_bad_rows_are_reported() -> void:
	for bad: Dictionary in [{"level_id": "nowhere"}, {"moment": "during"}, {"speaker": "nobody"}]:
		var errors := DataLoader.new()
		var tables := {}
		for table: String in Dialogues.OWN_TABLES:
			tables[table] = errors.load_table(table)
		var row := {"id": "x", "level_id": "dunes_01", "moment": "before",
				"speaker": "storyteller"}
		row.merge(bad, true)
		tables["dialogues"] = {"x": row}
		assert_eq(Dialogues.new(errors, tables).scene("dunes_01", "before"), [], str(bad))
		assert_gt(errors.errors.size(), 0, str(bad))


## E12-9: each region opens with its chapter, meets its Titan and ends with its chapter. Chapter 1
## was rewritten (#879): its Titan scene and its end are played, not told.
func test_every_region_is_framed_by_its_moments() -> void:
	for region in campaign.regions().slice(1):
		var ids := campaign.region_level_ids(region)
		var last := ids[ids.size() - 1]
		for scene: Array in [[ids[0], "chapter_intro"], [last, "titan_intro"], [last, "chapter_end"]]:
			assert_gt(dialogues.scene(scene[0], scene[1]).size(), 0, str(scene))


func test_a_region_moment_on_the_wrong_level_is_reported() -> void:
	for bad: Array in [["dunes_02", "chapter_intro"], ["dunes_19", "titan_intro"],
			["dunes_01", "chapter_end"]]:
		var errors := DataLoader.new()
		var tables := {}
		for table: String in Dialogues.OWN_TABLES:
			tables[table] = errors.load_table(table)
		tables["dialogues"] = {"x": {"id": "x", "level_id": bad[0], "moment": bad[1],
				"speaker": "storyteller"}}
		assert_eq(Dialogues.new(errors, tables).scene(bad[0], bad[1]), [], str(bad))
		assert_gt(errors.errors.size(), 0, str(bad))
	assert_eq(Dialogues.BEFORE_LEVEL.back(), "before")
	assert_eq(Dialogues.AFTER_WIN.front(), "after")


## E12-9: the Book offers again the scenes read, and only the moments read.
func test_read_scenes_lists_what_was_read_in_level_order() -> void:
	var read := ["dunes_05:after", "dunes_01:before", "dunes_20:after", "dunes_02:before"]
	var is_seen := func(level_id: String, moment: String) -> bool:
		return "%s:%s" % [level_id, moment] in read
	var scenes := dialogues.read_scenes(campaign.level_ids(), is_seen)
	assert_eq(scenes.map(func(s: Dictionary) -> Array: return [s["level_id"], s["after"]]),
			[["dunes_01", false], ["dunes_05", true], ["dunes_20", true]])
	assert_eq(scenes[0]["lines"], dialogues.steps("dunes_01", "before"), "chapter intro not read")
	assert_eq(scenes[2]["lines"], dialogues.steps("dunes_20", "after"))
	assert_eq([scenes[1]["region"], scenes[1]["number"]], ["amber_dunes", 5])
	assert_eq(scenes.map(func(s: Dictionary) -> String: return s["moment"]),
			["before", "after", "after"])
	assert_eq(scenes[2]["chapter"], 1)
	var all := dialogues.read_scenes(campaign.level_ids(), func(_l: String, _m: String) -> bool:
		return true)
	assert_eq(all[all.size() - 1]["chapter"], campaign.regions().size())
	assert_eq(dialogues.read_scenes(campaign.level_ids(), func(_l: String, _m: String) -> bool:
			return false), [])


## E12-9 follow-up: the Book names each level scene by its title.
func test_every_level_scene_has_a_title() -> void:
	var text := FileAccess.get_file_as_string("res://data/i18n/strings.csv")
	for id in campaign.level_ids():
		for moment: String in ["before", "after"]:
			if not dialogues.scene(id, moment).is_empty():
				assert_string_contains(text, "
dialogue.%s_%s.title," % [id, moment])


## #879: the scenes of the script, each short enough.
func test_chapter_one_has_its_ten_scenes_of_forty_seconds_at_most() -> void:
	var scenes := {"dunes_01": ["before"], "dunes_03": ["after"], "dunes_05": ["after"],
			"dunes_08": ["after"], "dunes_10": ["before", "after"], "dunes_15": ["after"],
			"dunes_18": ["after"], "dunes_20": ["before", "after"]}
	var text := {}
	var file := FileAccess.open("res://data/i18n/strings.csv", FileAccess.READ)
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() > 1:
			text[row[0]] = row[1]
	for id: String in scenes:
		for moment: String in scenes[id]:
			var seconds := 0.0
			for step: Dictionary in dialogues.steps(id, moment):
				# 17 letters a second read; a silence its time, another direction half a second.
				if step["text_key"] != "":
					seconds += text[step["text_key"]].length() / 17.0
				else:
					seconds += float(step["value"]) if step["action"] == "silence" else 0.5
			assert_between(seconds, 3.0, 40.0, "%s %s" % [id, moment])


func test_catch_up_gives_the_reached_scenes_in_order_with_a_black_between() -> void:
	var found := dialogues.catch_up(campaign.level_ids(),
			func(id: String) -> bool: return id in ["dunes_01", "dunes_03"])
	assert_eq(found["read"], [["dunes_01", "chapter_intro"], ["dunes_01", "before"], ["dunes_01", "after"],
			["dunes_03", "after"]])
	assert_eq(found["steps"].filter(func(step: Dictionary) -> bool:
			return step["scene"].begins_with("pause_")).size(), 3)
