class_name StoryPage
extends GamePopup
## The story page a monster opens at heart 3, on parchment. Display only.

var _text := GamePopup.make_line(&"ParchmentLabel")


func _init() -> void:
	super()
	use_parchment()
	add_content(_text)
	add_button(tr("ui.friendship.close"), true).pressed.connect(hide)
	hide()


func show_page(id: String) -> void:
	set_title(tr("monster.%s.name" % id))
	_text.text = tr("monster.%s.page" % id)
	show()


func get_text() -> String:
	return _text.text
