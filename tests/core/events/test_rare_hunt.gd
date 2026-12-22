extends GutTest
## #793: the weekly hunt for rare colours.

const MONDAY := 1797836400  # 2026-12-21 07:00 UTC, a Monday
const WEEK := 7 * 86400

var _hunt: RareHunt
var _rules: CaptureRules


func before_all() -> void:
	var loader := DataLoader.new()
	_hunt = RareHunt.load_from(loader)
	_rules = CaptureRules.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


func test_one_monster_from_monday_to_sunday() -> void:
	var first := _hunt.monster_of(MONDAY)
	assert_has(_hunt.monster_ids(), first)
	assert_eq(_hunt.monster_of(MONDAY + 6 * 86400), first, "Sunday")
	assert_eq(RareHunt.week_of(MONDAY + WEEK), RareHunt.week_of(MONDAY) + 1)


func test_every_monster_has_its_turn_and_none_twice_in_a_row() -> void:
	var count := _hunt.monster_ids().size()
	var week := RareHunt.week_of(MONDAY)
	var start := MONDAY + (count - posmod(week, count)) * WEEK
	var seen := {}
	for i in count:
		seen[_hunt.monster_of(start + i * WEEK)] = true
	assert_eq(seen.size(), count)
	var last := ""
	for i in count * 4:
		var hunted := _hunt.monster_of(start + i * WEEK)
		assert_ne(hunted, last, "week %d" % i)
		last = hunted


func test_only_the_hunted_monster_gets_five_times_the_chance() -> void:
	var hunted := _hunt.monster_of(MONDAY)
	var other := _hunt.monster_ids().filter(
			func(id: String) -> bool: return id != hunted)[0] as String
	assert_eq(_hunt.multiplier(), 5.0)
	assert_almost_eq(_rules.rare_chance_of(hunted, "common", MONDAY),
			_rules.rare_chance("common") * 5.0, 0.0001)
	assert_eq(_rules.rare_chance_of(other, "common", MONDAY), _rules.rare_chance("common"))


func test_the_furthest_open_level_is_the_place() -> void:
	var campaign := Campaign.load_from(DataLoader.new())
	var state := PlayerState.new_game(MONDAY)
	var first: String = campaign.level(campaign.level_ids()[0])["captures"][0]
	assert_eq(RareHunt.place_of(first, campaign, state)["level_id"], campaign.level_ids()[0])
	var last: String = campaign.level(campaign.level_ids()[-1])["captures"][0]
	var place := RareHunt.place_of(last, campaign, state)
	if place["level_id"] == "":
		assert_ne(place["region"], "", "says which region")


func test_the_card_is_done_once_the_colours_are_owned() -> void:
	var board := EventBoard.load_from(DataLoader.new())
	var state := PlayerState.new_game(MONDAY)
	var hunted := _hunt.monster_of(MONDAY)
	var data := state.to_dict()
	data["monsters"][hunted] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": MONDAY, "rare_colours": true}
	var cards := board.states(PlayerState.from_dict(data), MONDAY).filter(
			func(card: Dictionary) -> bool: return card["screen"] == "rare_hunt")
	assert_eq(cards[0]["boss_id"], hunted)
	assert_eq(cards[0]["status"], "done")
	assert_almost_eq(cards[0]["rare_chance"] as float, 0.05, 0.0001)
