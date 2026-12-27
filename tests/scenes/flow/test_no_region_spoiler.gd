extends GutTest
## #808: a new game never names a region still in the Mist.

const MAIN := preload("res://scenes/main.tscn")
const NOW := 1796083200
const HIDDEN: Array[String] = ["deep_archipelago", "forest_lanterns", "granite_forges"]

var _main: Control


func before_each() -> void:
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	var data := PlayerState.new_game(NOW).to_dict()
	# Every monster met: their cards and sheets say where to find them.
	for id: String in catalog.ids():
		data["thread_of_fate"][id] = 1
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	_main = MAIN.instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


## The region names found in any text of the game, hidden or shown.
func _spoilers(node: Node = _main, found: PackedStringArray = []) -> PackedStringArray:
	var texts: Array[String] = []
	if node is Label or node is Button or node is RichTextLabel:
		texts.append(tr(node.text))
	if node is Control:
		texts.append(node.tooltip_text)
	for region: String in HIDDEN:
		var name_of := tr("region.%s.name" % region)
		for text: String in texts:
			if name_of in text or text == tr("region.%s.short" % region):
				found.append("%s: %s" % [node.name, text])
	for child in node.get_children():
		_spoilers(child, found)
	return found


func _assert_clean(where: String) -> void:
	await wait_process_frames(2)
	assert_eq(_spoilers(), PackedStringArray(), where)


func test_no_screen_names_a_closed_region() -> void:
	await _assert_clean("home")
	_main.show_campaign()
	var campaign: CampaignScreen = _main.get_campaign()
	for region: String in campaign.get_region_ids():
		campaign.show_region(region)
		await _assert_clean("campaign " + region)
	campaign.open_level("forest_05")
	await _assert_clean("locked level")
	_main._open_grimoire()
	var grimoire: GrimoireScreen = _main.get_grimoire()
	await _assert_clean("grimoire")
	grimoire.open_regions()
	await _assert_clean("region rewards")
	for id: String in MonsterCatalog.load_from(DataLoader.new()).ids():
		grimoire.open_sheet(id)
		assert_eq(_spoilers(), PackedStringArray(), "sheet of " + id)
	_main.open_titles()
	await _assert_clean("titles")
	_main.show_book()
	await _assert_clean("book")
	_main.show_letter()
	await _assert_clean("patch notes")


## The weekly hunt says where its monster is (#793): not by the name of a closed region.
func test_the_hunt_card_names_no_closed_region() -> void:
	var hunt := RareHunt.load_from(DataLoader.new())
	var campaign := Campaign.load_from(DataLoader.new())
	var now := NOW
	while not RareHunt.place_of(hunt.monster_of(now), campaign, _main.player)["region"] in HIDDEN:
		now += 7 * 86400
	_main.clock = func() -> int: return now
	_main.show_tab("events")
	var events: EventsScreen = _main.get_events()
	events.get_tab_button("weekly").pressed.emit()
	await _assert_clean("events, week")
	assert_string_contains(events.get_card_text("rare_hunt"), tr(Campaign.HIDDEN_REGION_KEY))


func test_no_patch_note_names_a_region() -> void:
	for file: String in DirAccess.get_files_at("res://data/patch_notes"):
		if not file.ends_with(".csv"):
			continue
		var lines := FileAccess.get_file_as_string("res://data/patch_notes/" + file).split("\n", false)
		for i in range(1, lines.size()):
			var text := tr(lines[i].strip_edges().get_slice(",", 3))
			for region: String in HIDDEN:
				assert_false(tr("region.%s.name" % region) in text, "%s: %s" % [file, text])


func test_the_shadows_to_come_say_no_name_and_no_number() -> void:
	_main.show_campaign()
	var chooser: RegionChooser = _main.get_campaign().get_region_chooser()
	chooser.show()
	await _assert_clean("region chooser")
	for row in chooser.get_shadows():
		var text := row.get_row_text()
		assert_true(text.begins_with(tr("ui.region.hidden")), text)
		for word: String in ["Pics", "Toundra"]:
			assert_false(word in text, text)
		for digit in 10:
			assert_false(str(digit) in text, text)


func test_the_first_shadow_holds_once_the_last_titan_is_beaten() -> void:
	_main.show_campaign()
	var chooser: RegionChooser = _main.get_campaign().get_region_chooser()
	chooser.show_shadows(true)
	assert_string_contains(chooser.get_shadows()[0].get_row_text(), tr("ui.region.shadow.holds"))


func test_a_tap_on_a_shadow_opens_nothing() -> void:
	_main.show_campaign()
	var chooser: RegionChooser = _main.get_campaign().get_region_chooser()
	chooser.show()
	await wait_process_frames(2)
	var row := chooser.get_shadows()[1]
	row.pressed.emit()
	assert_true(chooser.visible)
	assert_eq(row.is_trembling(), not Motion.is_reduced())

