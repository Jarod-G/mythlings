class_name AudioToggles
extends SettingsCard
## The Son card of the settings (E8-5, #775): music and sounds, each a volume slider and a switch on
## one line, then vibrations, saved on the device through AudioDirector / AudioSettings.

const LABEL_WIDTH := 72.0
const DIMMED := 0.35

## Set it before the node enters the tree to inject one (tests); otherwise the shared director.
var audio: AudioDirector

var _buttons := {}  # setting key -> CheckButton
var _sliders := {}  # "sound" / "music" -> HSlider (volume, percent)


func _ready() -> void:
	if audio == null:
		audio = AudioDirector.of(self)
	for key: String in ["music", "sound", "vibration"]:
		var button := CheckButton.new()
		button.button_pressed = audio.settings.get(key)
		button.toggled.connect(_on_toggled.bind(key))
		dress_switch(button)
		_buttons[key] = button
		if key == "vibration":
			button.text = tr("ui.settings.%s" % key)
			add_row(button)
		else:
			_add_volume_row(key, button)
	audio.attach_buttons(self)


func get_slider(key: String) -> HSlider:
	return _sliders.get(key)


## Name, volume (0 to 100 percent, saved as it moves) and switch. A new sounds volume is heard.
func _add_volume_row(key: String, button: CheckButton) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = tr("ui.settings.%s" % key)
	label.custom_minimum_size.x = LABEL_WIDTH
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = AudioSettings.MAX_VOLUME
	slider.step = 5
	slider.value = audio.settings.get(key + "_volume")
	slider.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(percent: float) -> void:
		if key == "sound":
			audio.set_sound_volume(int(percent))
			audio.play_sfx(&"hit")
		else:
			audio.set_music_volume(int(percent)))
	row.add_child(slider)
	button.tooltip_text = label.text
	row.add_child(button)
	add_row(row)
	_sliders[key] = slider
	_dim(key)


func get_toggle(key: String) -> CheckButton:
	return _buttons.get(key)


## The volume of a sound turned off is dimmed: it does nothing.
func _dim(key: String) -> void:
	if _sliders.has(key):
		_sliders[key].modulate.a = 1.0 if _buttons[key].button_pressed else DIMMED


func _on_toggled(on: bool, key: String) -> void:
	_dim(key)
	match key:
		"sound":
			audio.set_sound(on)
		"music":
			audio.set_music(on)
		"vibration":
			audio.set_vibration(on)
