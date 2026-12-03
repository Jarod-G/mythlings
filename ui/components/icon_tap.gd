class_name IconTap
extends RefCounted
## A tap on an icon tells what it is (E10-61): the glossary entry of its term opens in an
## `InfoTooltip`. A tap is a press and a release that stay put; a drag that starts on the icon is
## left alone (the parent scrolls). `tooltip_text` never shows on a phone, so icons use this.

const TAP_SLOP := 12.0
## Terms that are not named after the icon or the token.
const TERM_OF := {"xp": "xp_storyteller"}


## The glossary term of an icon `id` (a currency, an element or "xp"), "" when it has none.
static func term_of(id: String) -> String:
	var term: String = TERM_OF.get(id, id)
	return term if term in Glossary.TERMS else ""


## Makes a tap on `control` open the entry of `term_source`, a Callable returning the term (it may
## change with what the control shows). The control keeps passing the events up.
static func attach(control: Control, term_source: Callable) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_PASS
	var press := {"at": Vector2.INF}
	control.gui_input.connect(func(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		var motion := event as InputEventMouseMotion
		if button and button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				press["at"] = button.position
			else:
				var started: Vector2 = press["at"]
				press["at"] = Vector2.INF
				if started != Vector2.INF and started.distance_to(button.position) <= TAP_SLOP:
					var term: String = term_source.call()
					if term != "":
						InfoTooltip.show_term(control, term)
		elif motion and press["at"] != Vector2.INF \
				and (press["at"] as Vector2).distance_to(motion.position) > TAP_SLOP:
			press["at"] = Vector2.INF)
