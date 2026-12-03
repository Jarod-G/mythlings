extends SceneTree
## Draws the squeak of a new capture (E10-57), made for the game, into `assets/audio/sfx/capture.wav`:
## godot --headless -s res://tools/audio/build_capture_sound.gd
## Two quick rising chirps (a sine sweep with a little vibrato and a soft envelope), 22.05 kHz mono.

const OUTPUT := "res://assets/audio/sfx/capture.wav"
const RATE := 22050
## [start Hz, end Hz, seconds, gap seconds] of each chirp.
const CHIRPS := [[700.0, 1500.0, 0.13, 0.04], [950.0, 1900.0, 0.16, 0.0]]


func _init() -> void:
	var samples := PackedByteArray()
	for chirp: Array in CHIRPS:
		var count := int(RATE * chirp[2])
		var phase := 0.0
		for i in count:
			var t := float(i) / count
			var frequency := lerpf(chirp[0], chirp[1], t) * (1.0 + 0.03 * sin(TAU * 28.0 * t))
			phase += TAU * frequency / RATE
			var envelope := minf(t / 0.08, 1.0) * pow(1.0 - t, 0.6)
			var value := (sin(phase) + 0.3 * sin(phase * 2.0)) * envelope * 0.45
			samples.append_array(_sample(value))
		for i in int(RATE * chirp[3]):
			samples.append_array(_sample(0.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = samples
	var error := stream.save_to_wav(OUTPUT)
	print("%s: %d bytes, error %d" % [OUTPUT, samples.size(), error])
	quit(error)


func _sample(value: float) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(2)
	bytes.encode_s16(0, clampi(roundi(value * 32767.0), -32768, 32767))
	return bytes
