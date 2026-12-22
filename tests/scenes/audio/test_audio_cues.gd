extends GutTest
## E8-5: each main C1 event has a sound; ultimate, KO and victory also vibrate.


func test_combat_events_have_a_sound() -> void:
	assert_eq(AudioCues.for_event({"type": "action"})["sfx"], &"attack")
	assert_eq(AudioCues.for_event({"type": "ultimate"})["sfx"], &"ultimate")
	assert_eq(AudioCues.for_event({"type": "damage", "amount": 12})["sfx"], &"hit")
	assert_eq(AudioCues.for_event({"type": "death"})["sfx"], &"ko")
	assert_eq(AudioCues.for_event({"type": "end", "winner": "player"})["sfx"], &"victory")
	assert_eq(AudioCues.for_event({"type": "end", "winner": "enemy"})["sfx"], &"defeat")
	assert_eq(AudioCues.for_event({"type": "end", "winner": "none"})["sfx"], &"defeat")


func test_absorbed_hits_and_minor_events_are_silent() -> void:
	assert_eq(AudioCues.for_event({"type": "damage", "amount": 0})["sfx"], &"")
	for type in ["spawn", "heal", "shield", "status", "energy"]:
		assert_eq(AudioCues.for_event({"type": type})["sfx"], &"", type)


func test_only_key_events_vibrate() -> void:
	assert_gt(AudioCues.for_event({"type": "ultimate"})["vibrate_ms"], 0)
	assert_gt(AudioCues.for_event({"type": "death"})["vibrate_ms"], 0)
	assert_gt(AudioCues.for_event({"type": "end", "winner": "player"})["vibrate_ms"], 0)
	assert_eq(AudioCues.for_event({"type": "end", "winner": "enemy"})["vibrate_ms"], 0)
	assert_eq(AudioCues.for_event({"type": "action"})["vibrate_ms"], 0)
	assert_eq(AudioCues.for_event({"type": "damage", "amount": 5})["vibrate_ms"], 0)


func test_every_cue_file_exists() -> void:
	for cue: StringName in AudioCues.SFX:
		assert_true(ResourceLoader.exists(AudioCues.SFX[cue]), String(cue))
	for track: StringName in AudioCues.MUSIC:
		assert_true(ResourceLoader.exists(AudioCues.MUSIC[track]), String(track))


## #777: the ultimate sounds like its caster's element, and the shield has its own sounds.
func test_a_sound_per_element() -> void:
	for element: String in ["flame", "tide", "sylve", "rock", "storm", "frost", "light", "mist"]:
		var cue: StringName = AudioCues.for_event({"type": "ultimate"}, element)["sfx"]
		assert_eq(cue, StringName("ult_" + element))
		assert_true(ResourceLoader.exists(AudioCues.SFX[cue]), element)
	assert_eq(AudioCues.for_event({"type": "ultimate"}, "none")["sfx"], &"ultimate")
	for cue: StringName in [&"shield_block", &"shield_break"]:
		assert_true(ResourceLoader.exists(AudioCues.SFX[cue]), cue)


func test_the_loudest_moment_falls_on_the_impact() -> void:
	assert_almost_eq(AudioCues.lead_of(&"ult_flame", 0.5), 0.27, 0.001)
	assert_eq(AudioCues.lead_of(&"ult_light", 0.5), 0.0, "a slow rise starts at once")
	assert_eq(AudioCues.lead_of(&"shield_block", 0.0), 0.0)
