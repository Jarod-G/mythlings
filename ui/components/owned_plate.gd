class_name OwnedPlate
extends CurrencyChip
## The total owned of a currency on a small plate (#902), on the monster sheet and in the Grimoire
## header: compact number, the exact one and "Où en gagner" on a tap, a red edge when it is short.
## Display only.

## The player wants the place where `currency` is earned.
signal earn_requested(currency: String)

const SIZE := Vector2(92, 38)

var _info := Button.new()
## Drawn over the whole plate, outside its content margins.
var _edge := StyleBoxFlat.new()
var _short := false
var _total := 0


func _init() -> void:
	super()
	custom_minimum_size = SIZE
	size = SIZE
	_edge.draw_center = false
	_edge.border_color = UiPalette.DANGER
	_edge.set_border_width_all(2)
	_edge.set_corner_radius_all(8)
	draw.connect(func() -> void:
		if _short:
			draw_style_box(_edge, Rect2(Vector2.ZERO, self.size)))
	_info.flat = true
	_info.focus_mode = Control.FOCUS_NONE
	_info.pressed.connect(_explain)
	add_child(_info)


func show_total(currency: String, amount: int, short := false) -> void:
	_total = amount
	show_amount(currency, amount)
	_short = short
	queue_redraw()


func is_short() -> bool:
	return _short


func get_button() -> Button:
	return _info


func _explain() -> void:
	var tooltip := InfoTooltip.show_text(_info, tr("glossary.%s.title" % _currency),
			"%s\n%s" % [tr("ui.grimoire.owned_amount") % _total, tr("glossary.%s.text" % _currency)])
	tooltip.add_action(tr("ui.home.earn"), earn_requested.emit.bind(_currency))
