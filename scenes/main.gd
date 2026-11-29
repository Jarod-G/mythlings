extends Control
## Placeholder home screen: title, menu music and the sound / music / vibration toggles (E8-5).


func _ready() -> void:
	var audio := AudioDirector.of(self)
	audio.play_music(&"menu")
	audio.attach_buttons(self)
