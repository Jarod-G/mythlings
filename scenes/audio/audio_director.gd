class_name AudioDirector
extends Node
## Plays sound effects, music and vibration (E8-5), honoring the player's AudioSettings.
## One instance lives under the scene tree root and survives scene changes: get it with
## `AudioDirector.of(self)`. Display feedback only, no game logic.

signal sfx_played(cue: StringName)
signal vibrated(ms: int)
signal cry_played(monster_id: String)

const NODE_NAME := "AudioDirector"
const SFX_VOICES := 6
## The same cue is not replayed within this window; past it, it starts again on its own voice: fast
## replays never stack identical sounds.
const MIN_REPEAT_MS := 50
const MUSIC_VOLUME_DB := -8.0
## Fade out of the old track, then fade in of the new one.
const FADE_SECONDS := 0.4
const SILENT_DB := -40.0

static var _instance: AudioDirector

var settings: AudioSettings
## Vibration backend, swappable in tests. Does nothing on desktop.
var vibrate_backend: Callable = func(ms: int) -> void: Input.vibrate_handheld(ms)

var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _music_player: AudioStreamPlayer
var _music_track: StringName = &""
var _music_paused := false
## The track the player holds, which lags behind `_music_track` during a fade.
var _playing_track: StringName = &""
var _fade: Tween
var _loop_player: AudioStreamPlayer
var _loop: StringName = &""
## Decibels taken off the music (a story scene).
var _duck_db := 0.0
var _cry_player: AudioStreamPlayer
var _cry_until_ms := 0
var _catalog: MonsterCatalog
var _last_played_ms := {}
var _streams := {}


func _init(audio_settings: AudioSettings = null) -> void:
	if audio_settings == null:
		audio_settings = AudioSettings.new()
		audio_settings.load_settings()
	settings = audio_settings
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in SFX_VOICES:
		var voice := AudioStreamPlayer.new()
		_voices.append(voice)
		add_child(voice)
	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)
	_cry_player = AudioStreamPlayer.new()
	add_child(_cry_player)
	_loop_player = AudioStreamPlayer.new()
	add_child(_loop_player)
	_apply_volumes()


## The shared director, created under the tree root on first use.
static func of(node: Node) -> AudioDirector:
	if is_instance_valid(_instance):
		return _instance
	var root := node.get_tree().root
	_instance = root.get_node_or_null(NODE_NAME)
	if _instance == null:
		_instance = AudioDirector.new()
		_instance.name = NODE_NAME
		root.add_child.call_deferred(_instance)
	return _instance


func _ready() -> void:
	_update_music()


## Stops every playback when the director leaves the tree.
func _exit_tree() -> void:
	_music_player.stop()
	_cry_player.stop()
	_loop_player.stop()
	for voice in _voices:
		voice.stop()
	if _instance == self:
		_instance = null


## `pitch` 1.0 is the sound as it was made; a higher one is a smaller, squeakier voice.
func play_sfx(cue: StringName, pitch := 1.0) -> void:
	if cue == &"" or not settings.sound or not AudioCues.SFX.has(cue):
		return
	var now := Time.get_ticks_msec()
	if _last_played_ms.has(cue) and now - int(_last_played_ms[cue]) < MIN_REPEAT_MS:
		return
	_last_played_ms[cue] = now
	sfx_played.emit(cue)
	if not is_inside_tree():
		return
	var stream := _stream(AudioCues.SFX[cue])
	var voice := _voice_for(stream)
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.volume_db = sfx_volume_db(cue)
	voice.play()


## Silences `cue` if it is heard, over `fade` seconds (at once by default).
func stop_sfx(cue: StringName, fade := 0.0) -> void:
	if not is_inside_tree() or not AudioCues.SFX.has(cue):
		return
	var stream := _stream(AudioCues.SFX[cue])
	for voice in _voices:
		if not voice.playing or voice.stream != stream:
			continue
		if fade <= 0.0:
			voice.stop()
		else:
			var tween := create_tween()
			tween.tween_property(voice, "volume_db", -40.0, fade)
			tween.tween_callback(voice.stop)


## Plays `cue` so that its loudest moment falls `impact` seconds from now.
func play_sfx_on(cue: StringName, impact: float) -> void:
	var wait := AudioCues.lead_of(cue, impact)
	if wait <= 0.0 or not is_inside_tree():
		play_sfx(cue)
		return
	get_tree().create_timer(wait).timeout.connect(play_sfx.bind(cue))


## The volume `cue` plays at now, in decibels.
func sfx_volume_db(cue: StringName) -> float:
	return _db(settings.sound_volume, AudioCues.GAIN_DB.get(cue, 0.0))


## The voice already on `stream`, else the next one in turn.
func _voice_for(stream: AudioStream) -> AudioStreamPlayer:
	for voice in _voices:
		if voice.playing and voice.stream == stream:
			return voice
	var next := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	return next


## The cry of `monster_id`: its lineage's sound at its own pitch. A second cry asked for while one
## is heard is dropped: never two at once.
func play_cry(monster_id: String) -> void:
	if not settings.sound:
		return
	if _catalog == null:
		_catalog = MonsterCatalog.load_from(DataLoader.new())
	if not _catalog.has(monster_id):
		return
	var path: String = AudioCues.CRIES.get(_catalog.get_def(monster_id).lineage, "")
	var now := Time.get_ticks_msec()
	if path == "" or now < _cry_until_ms:
		return
	var pitch := AudioCues.pitch_of(monster_id)
	_cry_until_ms = now + int(_stream(path).get_length() / pitch * 1000.0)
	cry_played.emit(monster_id)
	if not is_inside_tree():
		return
	_cry_player.stream = _stream(path)
	_cry_player.pitch_scale = pitch
	_cry_player.play()


func vibrate(ms: int) -> void:
	if ms <= 0 or not settings.vibration:
		return
	vibrated.emit(ms)
	vibrate_backend.call(ms)


## Plays the sound and vibration of a C1 log event.
## `element` is the caster's; an ultimate lands `impact` seconds from now.
func play_event(event: Dictionary, element := "", impact := 0.0) -> void:
	var cue := AudioCues.for_event(event, element)
	play_sfx_on(cue["sfx"], impact)
	vibrate(cue["vibrate_ms"])


## Keeps `cue` sounding in a loop, `gain` decibels from its level, until `stop_loop`.
func play_loop(cue: StringName, gain := 0.0) -> void:
	_loop = cue
	_loop_player.volume_db = _db(settings.sound_volume, gain)
	if not settings.sound or not is_inside_tree():
		return
	var stream := _stream(AudioCues.SFX[cue])
	if _loop_player.playing and _loop_player.stream == stream:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_loop_player.stream = stream
	_loop_player.play()


func stop_loop() -> void:
	_loop = &""
	_loop_player.stop()


func current_loop() -> StringName:
	return _loop


## Lowers the music by `decibels` (0 gives it back).
func duck(decibels: float) -> void:
	_duck_db = decibels
	if _fade == null or not _fade.is_running():
		_music_player.volume_db = _music_db()


func _music_db() -> float:
	return _db(settings.music_volume, MUSIC_VOLUME_DB - _duck_db)


## Starts `track` (a key of AudioCues.MUSIC), looping. The same track keeps playing.
func play_music(track: StringName, fade_seconds := FADE_SECONDS) -> void:
	if track == _music_track:
		return
	_music_track = track
	_stop_fade()
	if not is_inside_tree() or not _music_player.playing:
		_music_player.stop()
		_update_music()
		return
	_fade = create_tween()
	# Back to the track still playing: no restart, its volume just comes back.
	if track != _playing_track:
		_fade.tween_property(_music_player, "volume_db", SILENT_DB, fade_seconds)
		_fade.tween_callback(func() -> void:
			_music_player.stop()
			_update_music())
	_fade.tween_property(_music_player, "volume_db", _music_db(), fade_seconds)


func _stop_fade() -> void:
	if _fade:
		_fade.kill()
		_fade = null


## Holds the music (the intro video has its own sound) or lets it go on.
func pause_music(paused: bool) -> void:
	_music_paused = paused
	_music_player.stream_paused = paused


func is_music_paused() -> bool:
	return _music_paused


func current_music() -> StringName:
	return _music_track


func is_music_playing() -> bool:
	return _music_player.playing


func set_sound(on: bool) -> void:
	settings.sound = on
	settings.save_settings()


func set_music(on: bool) -> void:
	settings.music = on
	settings.save_settings()
	_stop_fade()
	if _playing_track != _music_track:
		_music_player.stop()
	_apply_volumes()
	_update_music()


## The sound effects' volume, 0 to 100 percent.
func set_sound_volume(percent: int) -> void:
	settings.sound_volume = clampi(percent, 0, AudioSettings.MAX_VOLUME)
	settings.save_settings()
	_apply_volumes()


## The music's volume, 0 to 100 percent.
func set_music_volume(percent: int) -> void:
	settings.music_volume = clampi(percent, 0, AudioSettings.MAX_VOLUME)
	settings.save_settings()
	_stop_fade()
	if _playing_track != _music_track:
		_music_player.stop()
		_update_music()
	_apply_volumes()


## The volume of the voices and of the music player now, in decibels.
func volumes_db() -> Dictionary:
	return {"sound": _db(settings.sound_volume, 0.0), "music": _db(settings.music_volume, MUSIC_VOLUME_DB)}


func _apply_volumes() -> void:
	for voice in _voices:
		voice.volume_db = _db(settings.sound_volume, 0.0)
	_cry_player.volume_db = _db(settings.sound_volume, 0.0)
	_loop_player.volume_db = _db(settings.sound_volume, 0.0)
	_music_player.volume_db = _music_db()


## `base` lowered by `percent` of the full volume (0 is silent).
static func _db(percent: int, base: float) -> float:
	return -80.0 if percent <= 0 else base + linear_to_db(percent / float(AudioSettings.MAX_VOLUME))


func set_vibration(on: bool) -> void:
	settings.vibration = on
	settings.save_settings()


## Every button under `root` plays a click when pressed (a toggle when it is a toggle button).
func attach_buttons(root: Node) -> void:
	for node in root.find_children("*", "BaseButton", true, false):
		_attach_button(node)
	if root is BaseButton:
		_attach_button(root)


func _attach_button(button: BaseButton) -> void:
	if button.has_meta(&"audio_attached"):
		return
	button.set_meta(&"audio_attached", true)
	var cue := &"ui_toggle" if button.toggle_mode else &"ui_click"
	button.pressed.connect(play_sfx.bind(cue))


func _update_music() -> void:
	if not settings.music or _music_track == &"" or not AudioCues.MUSIC.has(_music_track):
		_music_player.stop()
		return
	if not is_inside_tree() or _music_player.playing:
		return
	var stream := _stream(AudioCues.MUSIC[_music_track])
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_music_player.stream = stream
	_playing_track = _music_track
	_music_player.play()
	_music_player.stream_paused = _music_paused


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path)
	return _streams[path]
