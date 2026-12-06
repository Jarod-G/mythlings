class_name AudioToggles
extends VBoxContainer
## Three separate switches for sound, music and vibration (E8-5), saved on the device through
## AudioDirector / AudioSettings.

## Set it before the node enters the tree to inject one (tests); otherwise the shared director.
var audio: AudioDirector

var _buttons := {}  # setting key -> CheckButton
var _sliders := {}  # "sound" / "music" -> HSlider (volume, percent)


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	if audio == null:
		audio = AudioDirector.of(self)
	for key in AudioSettings.KEYS:
		var button := CheckButton.new()
		button.text = tr("ui.settings.%s" % key)
		button.custom_minimum_size = Vector2(0, 48)
		button.button_pressed = audio.settings.get(key)
		button.toggled.connect(_on_toggled.bind(key))
		add_child(button)
		neutral(button)
		_buttons[key] = button
		if key in ["sound", "music"]:
			_add_volume(key)
	audio.attach_buttons(self)


## A switch whose row stays the colour of the others when on: the toggle carries the colour.
static func neutral(button: CheckButton) -> void:
	button.add_theme_stylebox_override(&"pressed", button.get_theme_stylebox(&"normal"))
	button.add_theme_stylebox_override(&"hover_pressed", button.get_theme_stylebox(&"hover"))


func get_slider(key: String) -> HSlider:
	return _sliders.get(key)


## A volume slider under its switch: 0 to 100 percent, saved as it moves.
func _add_volume(key: String) -> void:
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = AudioSettings.MAX_VOLUME
	slider.step = 5
	slider.value = audio.settings.get(key + "_volume")
	slider.custom_minimum_size = Vector2(0, 32)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(percent: float) -> void:
		if key == "sound":
			audio.set_sound_volume(int(percent))
		else:
			audio.set_music_volume(int(percent)))
	add_child(slider)
	_sliders[key] = slider


func get_toggle(key: String) -> CheckButton:
	return _buttons.get(key)


func _on_toggled(on: bool, key: String) -> void:
	match key:
		"sound":
			audio.set_sound(on)
		"music":
			audio.set_music(on)
		"vibration":
			audio.set_vibration(on)
