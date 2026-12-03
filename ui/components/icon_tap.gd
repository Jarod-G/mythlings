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


## Watches the presses on `control` and returns a Callable: true while the last press is a tap, not a
## drag. Screen positions are compared (`global_position`): when the parent scrolls under the finger the
## icon follows it, so its local position hardly moves while the finger travels.
static func guard(control: Control) -> Callable:
	var state := {"at": Vector2.INF, "dragged": false}
	control.gui_input.connect(func(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		var motion := event as InputEventMouseMotion
		var here := Vector2.INF
		if button and button.button_index == MOUSE_BUTTON_LEFT:
			here = button.global_position
			if button.pressed:
				state["at"] = here
				state["dragged"] = false
		elif motion:
			here = motion.global_position
		if state["at"] != Vector2.INF and here != Vector2.INF \
				and (state["at"] as Vector2).distance_to(here) > TAP_SLOP:
			state["dragged"] = true)
	return func() -> bool: return state["at"] != Vector2.INF and not state["dragged"]


## Makes a tap on `control` open the entry of `term_source`, a Callable returning the term (it may
## change with what the control shows). The control keeps passing the events up.
static func attach(control: Control, term_source: Callable) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_PASS
	var is_tap := guard(control)
	control.gui_input.connect(func(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed \
				and is_tap.call():
			var term: String = term_source.call()
			if term != "":
				InfoTooltip.show_term(control, term))
