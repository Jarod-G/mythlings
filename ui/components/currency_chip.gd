class_name CurrencyChip
extends PanelContainer
## A currency amount as a pill: icon and rounded number (E10-1).

var _icon := TextureRect.new()
var _amount := Label.new()


func _init() -> void:
	theme_type_variation = &"Chip"
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(_icon)
	box.add_child(_amount)
	add_child(box)


## `currency` is a PlayerState currency, "essences" or "fragments".
func show_amount(currency: String, amount: int) -> void:
	_icon.texture = UiIcons.texture("currency_" + currency)
	_amount.text = NumberFormat.compact(amount)


func get_icon() -> Texture2D:
	return _icon.texture


func get_amount_text() -> String:
	return _amount.text
