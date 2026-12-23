extends GutTest
## E8-5: the director honors each toggle, plays combat cues, music per screen, button clicks.

const PATH := "user://test_audio_director.cfg"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"

var _audio: AudioDirector
var _vibrations: Array[int] = []
var _cues: Array[StringName] = []


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	_vibrations.clear()
	_cues.clear()
	_audio = AudioDirector.new(AudioSettings.new(PATH))
	_audio.vibrate_backend = func(ms: int) -> void: _vibrations.append(ms)
	_audio.sfx_played.connect(func(cue: StringName) -> void: _cues.append(cue))
	add_child_autofree(_audio)
	watch_signals(_audio)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func test_sound_toggle_mutes_effects() -> void:
	_audio.play_sfx(&"hit")
	assert_signal_emit_count(_audio, "sfx_played", 1)
	_audio.set_sound(false)
	_audio.play_sfx(&"ko")
	assert_signal_emit_count(_audio, "sfx_played", 1)


func test_vibration_toggle_stops_vibration() -> void:
	_audio.play_event({"type": "death"})
	assert_eq(_vibrations.size(), 1)
	_audio.set_vibration(false)
	_audio.play_event({"type": "death"})
	assert_eq(_vibrations.size(), 1)


func test_music_toggle_is_separate_and_remembers_the_track() -> void:
	_audio.play_music(&"menu")
	_audio.set_sound(false)
	assert_true(_audio.is_music_playing(), "sound off keeps music")
	_audio.set_music(false)
	assert_false(_audio.is_music_playing())
	_audio.play_music(&"combat")
	assert_false(_audio.is_music_playing())
	_audio.set_music(true)
	assert_eq(_audio.current_music(), &"combat")
	assert_true(_audio.is_music_playing())


func test_toggles_are_saved() -> void:
	_audio.set_music(false)
	var read := AudioSettings.new(PATH)
	read.load_settings()
	assert_false(read.music)
	assert_true(read.sound)


func test_same_cue_is_not_stacked_at_once() -> void:
	_audio.play_sfx(&"hit")
	_audio.play_sfx(&"hit")
	_audio.play_sfx(&"attack")
	assert_signal_emit_count(_audio, "sfx_played", 2)


func test_buttons_click() -> void:
	var box := VBoxContainer.new()
	var button := Button.new()
	box.add_child(button)
	add_child_autofree(box)
	_audio.attach_buttons(box)
	_audio.attach_buttons(box)
	button.pressed.emit()
	assert_signal_emit_count(_audio, "sfx_played", 1, "attached once")
	assert_eq(get_signal_parameters(_audio, "sfx_played")[0], &"ui_click")


func test_toggles_component_drives_the_settings() -> void:
	var toggles := AudioToggles.new()
	toggles.audio = _audio
	add_child_autofree(toggles)
	for key in AudioSettings.KEYS:
		assert_true(toggles.get_toggle(key).button_pressed, key)
		assert_gte(toggles.get_toggle(key).size.y, 48.0, key)
	assert_eq(toggles.get_toggle("music").tooltip_text, "Musique")
	toggles.get_toggle("vibration").button_pressed = false
	assert_false(_audio.settings.vibration)
	assert_true(_audio.settings.sound)


func test_replay_plays_cues_with_a_visual_twin() -> void:
	var replay: CombatReplay = load("res://scenes/combat/combat_replay.tscn").instantiate()
	replay.audio = _audio
	add_child_autofree(replay)
	assert_eq(_audio.current_music(), &"combat")
	replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)))
	replay.step(0.8)
	assert_has(_cues, &"attack")
	assert_has(_cues, &"hit")
	assert_has(_cues, &"ko")
	assert_ne(replay.get_unit_view("p4").placeholder.modulate, Color.WHITE, "attack glow")
	replay.step(1.8)  # 2.6 s: p4 casts its ultimate
	assert_eq(replay.get_unit_view("p4").placeholder.modulate, CombatUnitView.ULTIMATE_FLASH)
	assert_has(_vibrations, AudioCues.VIBRATE_ULTIMATE_MS)


func test_skipped_replay_still_plays_the_end_jingle() -> void:
	var replay: CombatReplay = load("res://scenes/combat/combat_replay.tscn").instantiate()
	replay.audio = _audio
	add_child_autofree(replay)
	replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)), {}, true)
	replay.skip_to_result()
	assert_has(_cues, &"victory")
	assert_has(_vibrations, AudioCues.VIBRATE_VICTORY_MS)


func test_volumes_scale_the_effects_and_the_music_and_are_saved() -> void:
	assert_almost_eq(_audio.volumes_db()["sound"], 0.0, 0.01)
	assert_almost_eq(_audio.volumes_db()["music"], AudioDirector.MUSIC_VOLUME_DB, 0.01)
	_audio.set_sound_volume(50)
	_audio.set_music_volume(0)
	assert_lt(_audio.volumes_db()["sound"], -5.0)
	assert_eq(_audio.volumes_db()["music"], -80.0, "0 % is silent")
	var read := AudioSettings.new(PATH)
	read.load_settings()
	assert_eq(read.sound_volume, 50)
	assert_eq(read.music_volume, 0)
	var again := AudioDirector.new(read)
	add_child_autofree(again)
	assert_eq(again.volumes_db()["music"], -80.0, "a new director applies what was saved")


func test_every_region_has_its_track_and_every_lineage_its_cry() -> void:
	var loader := DataLoader.new()
	var rows := FileAccess.get_file_as_string("res://data/campaign_levels.csv").split("\n", false)
	for row: String in rows.slice(1):
		var region := row.get_slice(",", 1)
		assert_true(AudioCues.MUSIC.has(StringName(region)), region)
	var catalog := MonsterCatalog.load_from(loader)
	for id: String in ["ember_fox", "tide_sprite"]:
		assert_true(AudioCues.CRIES.has(catalog.get_def(id).lineage), id)
	for path: String in AudioCues.CRIES.values() + AudioCues.MUSIC.values():
		assert_not_null(load(path), path)


func test_two_cries_never_play_at_once() -> void:
	await wait_process_frames(2)
	_audio.play_cry("ember_fox")
	_audio.play_cry("tide_sprite")
	assert_signal_emit_count(_audio, "cry_played", 1)


func test_cries_follow_the_sound_setting() -> void:
	_audio.set_sound(false)
	_audio.play_cry("ember_fox")
	assert_signal_emit_count(_audio, "cry_played", 0)


func test_coming_back_before_the_fade_ends_keeps_the_track_playing() -> void:
	await wait_process_frames(2)
	_audio.set_music(true)
	_audio.play_music(&"menu")
	_audio.play_music(&"boss")
	_audio.play_music(&"menu")
	assert_eq(_audio.current_music(), &"menu")
	await wait_seconds(AudioDirector.FADE_SECONDS * 2.0 + 0.1)
	assert_true(_audio.is_music_playing())


## #759: a fight keeps its sounds, never a monster's cry.
func test_a_replay_with_an_ultimate_plays_no_cry() -> void:
	var replay: CombatReplay = load("res://scenes/combat/combat_replay.tscn").instantiate()
	replay.audio = _audio
	add_child_autofree(replay)
	var combat_log: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH))
	assert_true(combat_log["events"].any(func(e: Dictionary) -> bool: return e["type"] == "ultimate"))
	replay.setup(combat_log)
	replay.step(2.6)
	assert_has(_cues, &"ultimate")
	assert_signal_emit_count(_audio, "cry_played", 0)


## #742: the new fight and reward sounds.
func test_the_new_events_have_their_sound() -> void:
	for pair: Array in [[{"type": "damage", "amount": 5, "crit": true}, &"crit"],
			[{"type": "damage", "amount": 5}, &"hit"],
			[{"type": "damage", "amount": 0, "crit": true}, &""],
			[{"type": "heal", "amount": 3}, &"heal"], [{"type": "shield", "amount": 3}, &"shield"],
			[{"type": "heal", "amount": 0}, &""]]:
		assert_eq(AudioCues.for_event(pair[0])["sfx"], pair[1], str(pair[0]))
	for cue: StringName in [&"crit", &"heal", &"shield", &"level_up", &"coins"]:
		assert_not_null(load(AudioCues.SFX[cue]), str(cue))


func test_heal_and_shield_stay_under_hit_and_crit_stands_out() -> void:
	var hit := _audio.sfx_volume_db(&"hit")
	assert_lt(_audio.sfx_volume_db(&"heal"), hit)
	assert_lt(_audio.sfx_volume_db(&"shield"), hit)
	assert_gt(_audio.sfx_volume_db(&"crit"), hit)


func test_the_shields_of_the_start_make_one_sound() -> void:
	for i in 5:
		_audio.play_event({"type": "shield", "amount": 10})
	assert_eq(_cues, [&"shield"] as Array[StringName])


func test_rewards_are_heard_once() -> void:
	var list := RewardList.new()
	add_child_autofree(list)
	var audio := AudioDirector.of(self)
	await wait_process_frames(1)
	audio.settings.sound = true
	var heard: Array[StringName] = []
	var listen := func(cue: StringName) -> void: heard.append(cue)
	audio.sfx_played.connect(listen)
	await wait_seconds(0.1)
	list.show_entries([{"kind": "currency", "id": "gold", "amount": 40},
			{"kind": "storyteller", "amount": 10, "rank": 2, "rank_up": 1}])
	list.play()
	assert_eq(heard, [&"coins", &"level_up"] as Array[StringName])
	audio.sfx_played.disconnect(listen)


func test_gold_and_rank_gained_outside_a_fight_are_heard() -> void:
	var player := PlayerState.new_game(1796083200)
	StarterTeam.load_from(DataLoader.new()).grant(player, 1796083200)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.player = player
	main.clock = func() -> int: return 1796083200
	add_child_autofree(main)
	var audio := AudioDirector.of(self)
	await wait_seconds(0.2)
	audio.settings.sound = true
	var heard: Array[StringName] = []
	var listen := func(cue: StringName) -> void: heard.append(cue)
	audio.sfx_played.connect(listen)
	player.add_currency("gold", 50, 1796083200)
	await wait_process_frames(2)
	assert_eq(heard, [&"coins"] as Array[StringName])
	player.spend_currency("gold", 10, 1796083200)
	await wait_process_frames(2)
	assert_eq(heard.size(), 1, "spending is silent")
	audio.sfx_played.disconnect(listen)


## #777: in a fight the ultimate takes its caster's element, and waits for the impact.
func test_a_replay_plays_the_element_of_the_caster() -> void:
	_audio.play_event({"type": "ultimate"}, "flame", 0.5)
	assert_does_not_have(_cues, &"ult_flame", "not before its time")
	await wait_seconds(0.4)
	assert_has(_cues, &"ult_flame")
	_audio.play_event({"type": "ultimate"}, "light", 0.5)
	assert_has(_cues, &"ult_light", "a slow rise starts at the charge")
