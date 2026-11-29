class_name AudioToggles
extends VBoxContainer
## Three separate switches for sound, music and vibration (E8-5), saved on the device through
## AudioDirector / AudioSettings.

## Set it before the node enters the tree to inject one (tests); otherwise the shared director.
var audio: AudioDirector

var _buttons := {}  # setting key -> CheckButton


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
		_buttons[key] = button
	audio.attach_buttons(self)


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
