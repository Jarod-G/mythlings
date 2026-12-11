class_name CloudPopup
extends GamePopup
## "A newer cloud save exists" (E14-10): load it, or keep the phone's, which will replace it.
## Display only.

signal load_requested
signal keep_requested

var _line := GamePopup.make_line()


func _init() -> void:
	super()
	add_content(_line)
	add_button("", true).pressed.connect(func() -> void:
		hide()
		load_requested.emit())
	add_button("").pressed.connect(func() -> void:
		hide()
		keep_requested.emit())
	hide()


func _ready() -> void:
	set_title(tr("ui.cloud.title"))
	get_button(0).text = tr("ui.cloud.load")
	get_button(1).text = tr("ui.cloud.keep")


func open(level: int, monsters: int) -> void:
	_line.text = tr("ui.cloud.text") % [level, monsters]
	show()


func get_text() -> String:
	return _line.text
