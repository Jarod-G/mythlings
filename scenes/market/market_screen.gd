class_name MarketScreen
extends Control
## The Marché tab (E11-9): where the shops will be. Until they open it says "Bientôt"; the shop
## cards come with E11-11. Display only.

var _soon := Label.new()
var _line := Label.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.nav.shop"
	layout.add_child(title)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	for label: Label in [_soon, _line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	_soon.theme_type_variation = &"SectionLabel"
	_soon.text = "ui.market.soon"
	_line.theme_type_variation = &"SmallLabel"
	_line.text = "ui.market.teaser"
	card.add_child(box)
	layout.add_child(card)
	ScreenTemplate.apply(layout, title)


func get_text() -> String:
	return "%s\n%s" % [tr(_soon.text), tr(_line.text)]
