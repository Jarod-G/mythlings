extends GutTest
## #739: the region steps of the Grimoire, claimed once each, and the title of a full region.

const NOW := 1796083200
const REGION := "amber_dunes"

var loader: DataLoader
var rewards: GrimoireRewards
var state: PlayerState


func before_each() -> void:
	loader = DataLoader.new()
	rewards = GrimoireRewards.load_from(loader)
	state = PlayerState.new_game(NOW)


## Owns every monster captured in the region.
func _own_region() -> void:
	var data := state.to_dict()
	var campaign := Campaign.load_from(loader)
	for id in campaign.level_ids():
		if campaign.level(id)["region"] == REGION:
			for monster: String in campaign.level(id)["captures"]:
				data["monsters"][monster] = PlayerState._new_monster(NOW)
	state = PlayerState.from_dict(data)


func test_every_region_has_its_four_steps() -> void:
	assert_eq(loader.errors, PackedStringArray())
	for region in rewards.regions():
		for percent in GrimoireRewards.STEPS:
			assert_false(rewards.reward(region, percent).is_empty(), "%s %d" % [region, percent])


func test_a_step_is_claimed_once_when_reached() -> void:
	assert_false(rewards.claim(state, REGION, 100, NOW), "not reached")
	_own_region()
	assert_true(rewards.has_ready(state))
	var scales: int = state.to_dict()["currencies"]["scales"]
	assert_true(rewards.claim(state, REGION, 25, NOW))
	assert_eq(state.to_dict()["currencies"]["scales"], scales + rewards.reward(REGION, 25)["scales"])
	assert_false(rewards.claim(state, REGION, 25, NOW), "once")
	assert_true(GrimoireRewards.is_claimed(PlayerState.from_dict(state.to_dict()), REGION, 25))


func test_the_last_step_gives_the_title() -> void:
	_own_region()
	var titles := Titles.load_from(loader)
	assert_false(titles.is_met(state, "keeper_" + REGION, NOW))
	rewards.claim(state, REGION, 100, NOW)
	assert_true(titles.is_met(state, "keeper_" + REGION, NOW))
