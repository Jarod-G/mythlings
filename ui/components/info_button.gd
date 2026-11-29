class_name InfoButton
extends Button
## A button named after a glossary term (E10-6) that shows its definition in an InfoTooltip.

const MIN_SIZE := Vector2(48, 48)

var term := ""


func _init(p_term := "") -> void:
	term = p_term
	custom_minimum_size = MIN_SIZE
	focus_mode = Control.FOCUS_NONE
	pressed.connect(func() -> void: InfoTooltip.show_term(self, term))


func _ready() -> void:
	text = tr(Glossary.title_key(term))
