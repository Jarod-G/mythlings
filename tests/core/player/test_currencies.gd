extends GutTest
## E4-5: currencies. Credit and spend gold, scales, Mist Shards, awakening shards, essences (per
## element) and fragments (per monster); a spend never leaves a negative balance.

const NOW := 1796083200

var state: PlayerState


func before_each() -> void:
	state = PlayerState.new_game(NOW)


## A refused change leaves the state untouched and emits nothing.
func _assert_refused(done: bool, before: Dictionary) -> void:
	assert_false(done)
	assert_eq(state.to_dict(), before)


func test_every_currency_can_be_credited_and_spent() -> void:
	for currency in PlayerState.CURRENCIES:
		assert_true(state.add_currency(currency, 100, NOW), currency)
		assert_true(state.spend_currency(currency, 30, NOW), currency)
		assert_eq(state.get_currency(currency), 70, currency)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_each_element_has_its_own_essence() -> void:
	assert_true(state.add_essence("tide", 50, NOW))
	assert_true(state.spend_essence("tide", 20, NOW))
	for element in PlayerState.ELEMENTS:
		assert_eq(state.get_essence(element), 30 if element == "tide" else 0, element)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_each_monster_has_its_own_fragments_owned_or_not() -> void:
	assert_true(state.add_fragments("storm_hare", 12, NOW))
	assert_true(state.spend_fragments("storm_hare", 12, NOW))
	assert_true(state.add_fragments("ember_fox", 3, NOW))
	assert_eq([state.get_fragments("storm_hare"), state.get_fragments("ember_fox")], [0, 3])
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_the_whole_balance_can_be_spent_but_not_one_more() -> void:
	state.add_currency("gold", 10, NOW)
	state.add_essence("flame", 10, NOW)
	state.add_fragments("ember_fox", 10, NOW)
	var before := state.to_dict()
	_assert_refused(state.spend_currency("gold", 11, NOW), before)
	_assert_refused(state.spend_essence("flame", 11, NOW), before)
	_assert_refused(state.spend_fragments("ember_fox", 11, NOW), before)
	_assert_refused(state.spend_fragments("tide_sprite", 1, NOW), before)
	assert_true(state.spend_currency("gold", 10, NOW))
	assert_eq(state.get_currency("gold"), 0)


func test_zero_and_negative_amounts_are_refused() -> void:
	state.add_currency("gold", 10, NOW)
	var before := state.to_dict()
	for amount: int in [0, -5]:
		_assert_refused(state.add_currency("gold", amount, NOW), before)
		_assert_refused(state.spend_currency("gold", amount, NOW), before)
		_assert_refused(state.add_essence("flame", amount, NOW), before)
		_assert_refused(state.spend_essence("flame", amount, NOW), before)
		_assert_refused(state.add_fragments("ember_fox", amount, NOW), before)
		_assert_refused(state.spend_fragments("ember_fox", amount, NOW), before)


func test_unknown_ids_are_refused() -> void:
	var before := state.to_dict()
	for currency: String in ["gems", "essences", ""]:
		_assert_refused(state.add_currency(currency, 5, NOW), before)
		_assert_refused(state.spend_currency(currency, 5, NOW), before)
	_assert_refused(state.add_essence("wood", 5, NOW), before)
	_assert_refused(state.spend_essence("wood", 5, NOW), before)
	_assert_refused(state.add_fragments("Not An Id", 5, NOW), before)


func test_a_change_is_committed() -> void:
	watch_signals(state)
	state.add_currency("gold", 5, NOW + 60)
	state.spend_currency("gold", 5, NOW + 90)
	state.spend_currency("gold", 5, NOW + 120)
	assert_signal_emit_count(state, "changed", 2)
	assert_eq(state.get_updated_at(), NOW + 90)


func test_economy_csv_holds_the_gdd_values_only() -> void:
	var loader := DataLoader.new()
	var economy := loader.load_table("economy")
	assert_eq(loader.errors, PackedStringArray())
	var values := {}
	for id: String in economy:
		values[id] = economy[id]["value"]
	assert_eq(values, {"expedition_max_hours": 8.0, "campaign_sweep_daily_limit": 30.0,
			"catchup_cost_discount": 0.3, "catchup_cost_discount_level_gap": 20.0,
			"expedition_souls_per_monster_hour": 20.0, "expedition_gold_per_monster_hour": 10.0,
			"expedition_essence_hours_per_unit": 2.0, "echo_daily_attempts": 3.0,
			"daily_quest_count": 5.0, "quest_chest_scales": 20.0,
			"quest_chest_awakening_shards": 2.0, "quest_chest_cloth": 2.0, "rare_hunt_multiplier": 5.0,
			"titan_daily_attempts": 3.0, "titan_attempt_stock_max": 6.0,
			"cloth_campaign_first_win": 3.0, "cloth_campaign_win": 1.0, "cloth_quest": 1.0,
			"expedition_hours_per_cloth": 2.0, "mist_thread_well_floor": 1.0,
			"mist_thread_well_guardian": 5.0, "mist_thread_echo_attempt": 2.0})
