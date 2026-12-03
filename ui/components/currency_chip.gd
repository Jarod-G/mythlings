class_name CurrencyChip
extends PanelContainer
## A currency amount as a pill: icon and rounded number (E10-1). A gain seen on screen ticks up while
## coins fly into it (E10-12).

const TICK_SECONDS := 0.5

var _icon := TextureRect.new()
var _amount := Label.new()
## The currency and amount last shown, "" before the first.
var _currency := ""
var _value := 0
var _text := ""
var _tick: Tween


func _init() -> void:
	theme_type_variation = &"Chip"
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(_icon)
	box.add_child(_amount)
	add_child(box)
	# A tap names the currency, a drag still scrolls.
	IconTap.attach(self, func() -> String: return IconTap.term_of(_currency))


## `currency` is a PlayerState currency, "essences" or "fragments"; `prefix` comes before the number.
func show_amount(currency: String, amount: int, prefix := "") -> void:
	var gain := currency == _currency and amount > _value
	var from := _value
	_currency = currency
	_value = amount
	_icon.texture = UiIcons.texture("currency_" + currency)
	_text = prefix + NumberFormat.compact(amount)
	if _tick:
		_tick.kill()
	if not gain or Motion.is_reduced() or not is_visible_in_tree():
		_amount.text = _text
		return
	_tick = create_tween()
	_tick.tween_method(func(value: float) -> void:
		_amount.text = prefix + NumberFormat.compact(roundi(value)), float(from), float(amount),
				TICK_SECONDS)
	Motion.fly(_icon.texture, get_viewport_rect().get_center(), self)


func get_icon() -> Texture2D:
	return _icon.texture


## The amount it shows, or is ticking up to.
func get_amount_text() -> String:
	return _text


## The text on screen now.
func get_shown_text() -> String:
	return _amount.text
