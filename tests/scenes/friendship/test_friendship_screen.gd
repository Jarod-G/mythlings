extends GutTest
## Friendship on screen (#862): sheet, story page, result line and camp.

const ID := "tide_sprite"
const NOW := 1800000000

var _rules: Friendship


func before_all() -> void:
	_rules = Friendship.load_from(DataLoader.new())


func _state(points: int) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"][ID] = PlayerState._new_monster(NOW)
	data["friendship"]["points"][ID] = points
	return PlayerState.from_dict(data)


func _sheet(state: PlayerState) -> MonsterSheet:
	var sheet := MonsterSheet.new()
	add_child_autofree(sheet)
	sheet.setup(DataLoader.new())
	sheet.clock = func() -> int: return NOW
	sheet.show_monster(MonsterCatalog.load_from(DataLoader.new()).get_def(ID), state)
	return sheet


func test_the_plate_and_card_say_the_hearts() -> void:
	var sheet := _sheet(_state(1078))
	assert_eq(sheet.get_heart_plate().text, "3")
	assert_true(sheet.has_page_alert(), "page not read yet")
	sheet.get_heart_plate().pressed.emit()
	var card := sheet.get_friendship_card()
	assert_true(card.visible)
	assert_eq(card.get_hearts().get_full(), 3)
	assert_string_contains(card.get_way_text(), "1")
	assert_false(card.get_pet_button().disabled)


func test_petting_on_the_card_counts_once() -> void:
	var state := _state(0)
	var sheet := _sheet(state)
	sheet.get_heart_plate().pressed.emit()
	sheet.get_friendship_card().get_pet_button().pressed.emit()
	assert_eq(_rules.progress(state, ID)["points"], _rules.petting_points())
	assert_true(sheet.get_friendship_card().get_pet_button().disabled)


func test_reading_the_page_removes_the_alert() -> void:
	var sheet := _sheet(_state(700))
	sheet.get_heart_plate().pressed.emit()
	sheet.get_friendship_card().get_page_button().pressed.emit()
	assert_true(sheet.get_story_page().visible)
	assert_eq(sheet.get_story_page().get_text(), tr("monster.%s.page" % ID))
	assert_false(sheet.has_page_alert())
	assert_true(sheet.close_friendship(), "back closes the page first")


func test_best_of_takes_the_highest_heart_and_counts_the_others() -> void:
	var best := Friendship.best_of([{"monster_id": "a", "heart": 1},
			{"monster_id": "b", "heart": 3}, {"monster_id": "c", "heart": 2}])
	assert_eq(best, {"monster_id": "b", "heart": 3, "others": 2})
	assert_eq(Friendship.best_of([]), {})


func test_the_result_line_tells_the_gain() -> void:
	var line := HeartLine.new()
	add_child_autofree(line)
	line.show_gain({"monster_id": ID, "heart": 2, "others": 2}, "water")
	assert_eq(line.get_text(),
			tr("ui.friendship.trusts_and_others") % [tr("monster.%s.name" % ID), 2])
	assert_eq(line.get_hearts().get_full(), 2)
	line.show_gain({}, "")
	assert_eq(line.get_text(), "")


func test_camp_bonds_by_heart_and_lineage() -> void:
	assert_eq(CampBonds.pose({"hearts": 4, "lineage": "sylph"}), "")
	assert_eq(CampBonds.pose({"hearts": 5, "lineage": "sylph"}), CampBonds.DANCE)
	assert_eq(CampBonds.offset({"hearts": 0}, Vector2.UP), Vector2.ZERO)
	assert_gt(CampBonds.offset({"hearts": 4}, Vector2.RIGHT).x,
			CampBonds.offset({"hearts": 1}, Vector2.RIGHT).x)
	assert_true(CampBonds.waves({"hearts": 2}))
	var rows := DataLoader.new().load_table("monsters")
	for id: String in rows:
		assert_has(CampBonds.POSES, rows[id]["lineage"], id)


func test_the_camp_applies_the_bonds() -> void:
	var backdrop := HomeBackdrop.new()
	add_child_autofree(backdrop)
	backdrop.set_team(PackedStringArray([ID]))
	var usual := backdrop.get_team_feet()
	backdrop.set_bonds([{"hearts": 2, "lineage": "sylph"}])
	assert_ne(backdrop.get_team_feet(), usual, "closer to the fire or waving")
	assert_true(backdrop.is_waving(0))
